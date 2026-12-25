package com.tongji.daily.core

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import okhttp3.CookieJar
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONArray
import org.json.JSONObject
import java.net.URI
import java.net.URLDecoder
import java.util.UUID
import java.util.concurrent.TimeUnit

/**
 * 同济 Canvas 课堂批量扫码签到协议内核（100% 兼容鸿蒙版与 BatchTJ Android/iOS）。
 */
enum class CanvasSignStatus(val label: String, val isPositive: Boolean) {
    PENDING("等待中", false),
    SIGNING("签到中...", false),
    SUCCESS("签到成功", true),
    ALREADY_SIGNED("已签到", true),
    QR_EXPIRED("二维码过期", false),
    CREDENTIAL_EXPIRED("凭证失效", false),
    NOT_ENROLLED("未选该课", false),
    FAILED("签到失败", false),
    NETWORK_ERROR("网络异常", false)
}

data class CanvasAccount(
    val id: String = UUID.randomUUID().toString(),
    val displayName: String,
    val accessToken: String, // 规范化后的 "_canvas_middle_session=..."
    val selected: Boolean = true,
    val pinned: Boolean = false,
    val groupName: String = "默认分组"
)

data class CanvasSignResult(
    val accountId: String,
    val displayName: String,
    val status: CanvasSignStatus,
    val detail: String,
    val httpCode: Int = 0
)

data class CanvasHistoryRecord(
    val id: String = UUID.randomUUID().toString(),
    val timestampMs: Long = System.currentTimeMillis(),
    val qrUrl: String,
    val successCount: Int,
    val totalCount: Int,
    val summary: String
)

private const val COOKIE_NAME = "_canvas_middle_session"
const val CANVAS_LOGIN_PROBE_URL =
    "https://canvas.tongji.edu.cn/lms/mobile/forscan?courseCode=117029&rollCallToken=00000000000000000000000000000000_NORMAL_00000000000000000000000000000000"
private const val CANVAS_UA =
    "Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/139.0.0.0 Mobile Safari/537.36"
private val RETRY_DELAYS_MS = longArrayOf(0L, 80L, 200L, 400L, 750L)

private fun isEmpty404(code: Int, body: String): Boolean {
    if (code != 404) return false
    val trimmed = body.trim()
    return trimmed == "{}" || trimmed.isEmpty()
}

private fun extractVisibleText(html: String): String {
    return html
        .replace(Regex("<script\\b[^>]*>[\\s\\S]*?</script>", RegexOption.IGNORE_CASE), " ")
        .replace(Regex("<style\\b[^>]*>[\\s\\S]*?</style>", RegexOption.IGNORE_CASE), " ")
        .replace(Regex("<[^>]+>"), " ")
        .replace(Regex("&nbsp;|&#160;", RegexOption.IGNORE_CASE), " ")
        .replace("&amp;", "&")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&#39;", "'")
        .replace(Regex("\\s+"), " ")
        .trim()
}

/**
 * 规范化 Canvas Cookie：支持纯值、Cookie: 头、多 Cookie 串、handsome.eu.org 分享链接与双重编码修复。
 */
fun normalizeCanvasCookie(rawInput: String): String {
    var text = rawInput.trim()
    if (text.isEmpty()) return ""

    // 1. 支持分享链接（如 https://.../share?token=... 或含 _canvas_middle_session=...）
    val tokenQuery = Regex("[?&](?:token|accessToken|cookie)=([^&\\s]+)", RegexOption.IGNORE_CASE).find(text)
    if (tokenQuery != null) {
        text = runCatching { URLDecoder.decode(tokenQuery.groupValues[1], "UTF-8") }.getOrDefault(tokenQuery.groupValues[1])
    }

    // 2. 去除 Cookie: 前缀
    text = text.replace(Regex("^Cookie\\s*:\\s*", RegexOption.IGNORE_CASE), "").trim()

    // 3. 若是多 Cookie 串，提取 _canvas_middle_session 段
    val cookieMatch = Regex("_canvas_middle_session\\s*=\\s*([^;\\s]+)").find(text)
    var value = if (cookieMatch != null) cookieMatch.groupValues[1] else text.substringBefore(';').trim()
    value = value.removePrefix("$COOKIE_NAME=").trim()

    // 4. 修复常见双重编码（%252B -> %2B, %252F -> %2F, %253D -> %3D）
    if (value.contains("%25")) {
        value = value.replace("%252B", "%2B", ignoreCase = true)
            .replace("%252F", "%2F", ignoreCase = true)
            .replace("%253D", "%3D", ignoreCase = true)
    }
    // 5. 若含原始 + / = 且未编码，规范编码为 %2B / %2F / %3D
    if (value.contains("+") || value.contains("/") || value.contains("=")) {
        value = value.replace("+", "%2B").replace("/", "%2F").replace("=", "%3D")
    }

    return if (value.isBlank()) "" else "$COOKIE_NAME=$value"
}

/**
 * 严格校验同济 Canvas 课堂签到二维码链接（防止向非同济域名发送 Cookie）。
 */
fun validateCanvasQrUrl(rawUrl: String): Boolean {
    val url = rawUrl.trim()
    if (!url.startsWith("https://", ignoreCase = true) && !url.startsWith("http://", ignoreCase = true)) {
        return false
    }
    return runCatching {
        val host = (URI(url).host ?: "").lowercase()
        val isTongji = host == "tongji.edu.cn" || host.endsWith(".tongji.edu.cn")
        val lower = url.lowercase()
        val isSignPath = lower.contains("/lms/mobile/forscan") ||
            lower.contains("forscan") ||
            lower.contains("rollcall") ||
            lower.contains("checkin") ||
            lower.contains("sign")
        isTongji && isSignPath
    }.getOrDefault(false)
}

/**
 * 解析 Canvas 签到响应状态机（适配 2026-12 Canvas 升级：优先判凭证失效、剥离 script/style、识别偶发 404 {}）。
 */
fun parseSignInResponse(httpCode: Int, locationHeader: String?, htmlBody: String): Pair<CanvasSignStatus, String> {
    val loc = (locationHeader ?: "").lowercase()
    val rawLower = htmlBody.lowercase()
    if ((httpCode in 300..399 && (loc.contains("iam.tongji") || loc.contains("ids.tongji") || loc.contains("oauth2") || loc.contains("login"))) ||
        httpCode == 401 ||
        httpCode == 403 ||
        rawLower.contains("iam.tongji.edu.cn") ||
        rawLower.contains("ids.tongji.edu.cn") ||
        htmlBody.contains("统一身份认证")
    ) {
        return CanvasSignStatus.CREDENTIAL_EXPIRED to "Canvas 登录态已过期，请重新登录更新 Cookie"
    }

    if (isEmpty404(httpCode, htmlBody)) {
        return CanvasSignStatus.FAILED to "Canvas 服务端连续返回 HTTP 404 {}，请重试"
    }

    val text = extractVisibleText(htmlBody)
    val courseMatch = Regex("签到课程\\s*[:：]\\s*([^\\s]+)").find(text)
    val courseName = courseMatch?.groupValues?.getOrNull(1).orEmpty()
    val courseTag = if (courseName.isNotBlank() && courseName != "无") "（$courseName）" else ""

    return when {
        text.contains("已签过") || text.contains("已签到过") || text.contains("已经签到") || text.contains("已签到") || text.contains("重复签到") || text.contains("请勿重复") ->
            CanvasSignStatus.ALREADY_SIGNED to "此前已完成签到$courseTag"
        text.contains("二维码已过期") || text.contains("二维码过期") || text.contains("二维码已失效") || text.contains("二维码失效") ->
            CanvasSignStatus.QR_EXPIRED to "动态二维码已过期，请重新扫码$courseTag"
        text.contains("未加入此课程") || text.contains("未选") || text.contains("不在名单") || text.contains("无权限") || text.contains("不是该课程") ->
            CanvasSignStatus.NOT_ENROLLED to "该账号未加入此课程$courseTag"
        text.contains("签到超时") ->
            CanvasSignStatus.QR_EXPIRED to "本次点名已超时结束$courseTag"
        text.contains("签到成功") || text.contains("已成功签到") ->
            CanvasSignStatus.SUCCESS to "签到成功$courseTag"
        text.contains("签到失败") -> {
            val reason = Regex("签到失败\\s*[:：]\\s*([^\\s<,，。;；!！]+)").find(text)?.groupValues?.getOrNull(1) ?: "请重试"
            CanvasSignStatus.FAILED to "签到失败：$reason$courseTag"
        }
        else -> {
            val snippet = text.take(64)
            CanvasSignStatus.FAILED to if (snippet.isNotBlank()) "HTTP $httpCode：$snippet" else "请求异常 (HTTP $httpCode)"
        }
    }
}

/**
 * 兼容 BatchTJ Android/iOS 导出的 JSON 格式：
 * {"users":[{"displayName":"...","accessToken":"_canvas_middle_session=..."}]}
 * 或旧版顶层数组 [{"displayName":"...","accessToken":"..."}]。
 */
fun parseBatchTjImportText(rawText: String): List<CanvasAccount> {
    val text = rawText.trim()
    if (text.isEmpty()) return emptyList()

    val result = mutableListOf<CanvasAccount>()
    val jsonStart = text.indexOfFirst { it == '{' || it == '[' }
    if (jsonStart >= 0) {
        val candidate = text.substring(jsonStart)
        runCatching {
            val usersArr: JSONArray = if (candidate.startsWith("[")) {
                JSONArray(candidate)
            } else {
                val obj = JSONObject(candidate)
                obj.optJSONArray("users") ?: obj.optJSONArray("accounts") ?: JSONArray()
            }
            for (i in 0 until usersArr.length()) {
                val item = usersArr.optJSONObject(i) ?: continue
                val name = item.optString("displayName").ifBlank { item.optString("name", "账号 ${i + 1}") }
                val rawToken = item.optString("accessToken").ifBlank { item.optString("cookie", "") }
                val normalized = normalizeCanvasCookie(rawToken)
                if (normalized.isNotBlank()) {
                    result.add(
                        CanvasAccount(
                            displayName = name.trim(),
                            accessToken = normalized,
                            selected = true,
                            groupName = item.optString("groupName").ifBlank { "默认分组" }
                        )
                    )
                }
            }
        }
    }

    if (result.isEmpty()) {
        // 兜底：单条 Cookie 或分享链接
        val single = normalizeCanvasCookie(text)
        if (single.isNotBlank()) {
            result.add(CanvasAccount(displayName = "导入账号", accessToken = single))
        }
    }
    return result
}

fun exportBatchTjJson(accounts: List<CanvasAccount>): String {
    val root = JSONObject()
    val arr = JSONArray()
    for (acc in accounts) {
        val obj = JSONObject()
        obj.put("displayName", acc.displayName)
        obj.put("accessToken", acc.accessToken)
        arr.put(obj)
    }
    root.put("users", arr)
    return root.toString(2)
}

/**
 * 无状态并发批量签到客户端：每个账号使用独立无 CookieJar、禁用自动 3xx 重定向的 OkHttp 请求，彻底杜绝串号。
 */
object CanvasBatchClient {
    private val statelessClient: OkHttpClient = OkHttpClient.Builder()
        .cookieJar(CookieJar.NO_COOKIES)
        .followRedirects(false)
        .followSslRedirects(false)
        .connectTimeout(12, TimeUnit.SECONDS)
        .readTimeout(15, TimeUnit.SECONDS)
        .build()

    private data class RawCanvasReply(
        val code: Int,
        val location: String?,
        val body: String
    )

    private suspend fun fetchCanvasWithRetry(url: String, cookie: String): RawCanvasReply {
        var last = RawCanvasReply(404, null, "{}")
        for (waitMs in RETRY_DELAYS_MS) {
            if (waitMs > 0L) delay(waitMs)
            val req = Request.Builder()
                .url(url)
                .header("Cookie", cookie)
                .header("User-Agent", CANVAS_UA)
                .header("Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8")
                .header("Accept-Language", "zh-CN,zh;q=0.9,en;q=0.8")
                .header("Cache-Control", "no-cache")
                .header("Pragma", "no-cache")
                .header("Upgrade-Insecure-Requests", "1")
                .get()
                .build()
            statelessClient.newCall(req).execute().use { resp ->
                last = RawCanvasReply(
                    code = resp.code,
                    location = resp.header("Location"),
                    body = resp.body?.string().orEmpty()
                )
            }
            if (!isEmpty404(last.code, last.body)) {
                return last
            }
        }
        return last
    }

    suspend fun signOne(account: CanvasAccount, qrUrl: String): CanvasSignResult = withContext(Dispatchers.IO) {
        val cookie = normalizeCanvasCookie(account.accessToken)
        if (cookie.isBlank()) {
            return@withContext CanvasSignResult(
                accountId = account.id,
                displayName = account.displayName,
                status = CanvasSignStatus.CREDENTIAL_EXPIRED,
                detail = "无效的 _canvas_middle_session"
            )
        }
        try {
            val reply = fetchCanvasWithRetry(qrUrl.trim(), cookie)
            val (status, detail) = parseSignInResponse(reply.code, reply.location, reply.body)
            CanvasSignResult(
                accountId = account.id,
                displayName = account.displayName,
                status = status,
                detail = detail,
                httpCode = reply.code
            )
        } catch (e: Exception) {
            CanvasSignResult(
                accountId = account.id,
                displayName = account.displayName,
                status = CanvasSignStatus.NETWORK_ERROR,
                detail = "网络请求失败：${e.message ?: "请检查网络"}"
            )
        }
    }

    suspend fun signBatch(accounts: List<CanvasAccount>, qrUrl: String): List<CanvasSignResult> = coroutineScope {
        accounts.map { acc ->
            async(Dispatchers.IO) { signOne(acc, qrUrl) }
        }.awaitAll()
    }

    /**
     * 在线校验 Cookie 是否有效（使用 2026-12 新版三段式 rollCallToken 探测 canvas.tongji.edu.cn/lms/mobile/forscan，内置 404 {} 阶梯重试）。
     */
    suspend fun verifyCookie(cookie: String): Pair<Boolean, String> = withContext(Dispatchers.IO) {
        val normalized = normalizeCanvasCookie(cookie)
        if (normalized.isBlank()) {
            return@withContext false to "无效的 Cookie 格式"
        }
        try {
            val reply = fetchCanvasWithRetry(CANVAS_LOGIN_PROBE_URL, normalized)
            val loc = (reply.location ?: "").lowercase()
            val rawLower = reply.body.lowercase()
            if ((reply.code in 300..399 && (loc.contains("iam.tongji") || loc.contains("ids.tongji") || loc.contains("oauth2"))) ||
                reply.code == 401 ||
                reply.code == 403 ||
                rawLower.contains("iam.tongji.edu.cn") ||
                rawLower.contains("ids.tongji.edu.cn") ||
                reply.body.contains("统一身份认证")
            ) {
                return@withContext false to "凭证已失效，请重新登录获取 Cookie"
            }
            if (reply.code in 200..299) {
                val text = extractVisibleText(reply.body)
                val name = Regex("签到人员\\s*[:：]\\s*([^\\s<&\"'，,;；]+)").find(text)?.groupValues?.getOrNull(1).orEmpty()
                val userNo = Regex("学号\\s*/\\s*工号\\s*[:：]\\s*([0-9A-Za-z]{4,20})").find(text)?.groupValues?.getOrNull(1).orEmpty()
                if (name.isNotBlank() && userNo.isNotBlank()) return@withContext true to "$name ($userNo)"
                if (name.isNotBlank()) return@withContext true to name
                if (text.contains("二维码") || text.contains("签到")) return@withContext true to "凭证有效"
            }
            if (isEmpty404(reply.code, reply.body)) {
                return@withContext false to "Canvas 节点持续返回 404 {}，请稍后再试"
            }
            false to "凭证已失效 (HTTP ${reply.code})"
        } catch (e: Exception) {
            false to "校验失败：${e.message ?: "网络异常"}"
        }
    }
}
