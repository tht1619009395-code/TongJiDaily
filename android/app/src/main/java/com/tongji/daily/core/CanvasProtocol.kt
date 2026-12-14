package com.tongji.daily.core

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import okhttp3.CookieJar
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONArray
import org.json.JSONObject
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
private const val CANVAS_UA =
    "Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36"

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
    val lower = url.lowercase()
    return (lower.contains("tongji.edu.cn") || lower.contains("courses.tongji.edu.cn")) &&
        (lower.contains("forscan") || lower.contains("rollcall") || lower.contains("checkin") || lower.contains("sign"))
}

/**
 * 解析 Canvas 签到响应状态机。
 */
fun parseSignInResponse(httpCode: Int, locationHeader: String?, htmlBody: String): Pair<CanvasSignStatus, String> {
    val loc = (locationHeader ?: "").lowercase()
    if (httpCode in 300..399 && (loc.contains("iam.tongji") || loc.contains("ids.tongji") || loc.contains("login"))) {
        return CanvasSignStatus.CREDENTIAL_EXPIRED to "登录态已过期，请重新登录更新 Cookie"
    }
    val body = htmlBody
    val lower = body.lowercase()
    return when {
        body.contains("签到成功") || body.contains("已成功签到") ->
            CanvasSignStatus.SUCCESS to "签到成功"
        body.contains("已经签到") || body.contains("已签到") || body.contains("重复签到") || body.contains("请勿重复") ->
            CanvasSignStatus.ALREADY_SIGNED to "此前已完成签到"
        body.contains("二维码已过期") || body.contains("过期") || body.contains("失效") || body.contains("超时") ->
            CanvasSignStatus.QR_EXPIRED to "二维码已过期，请扫新码"
        body.contains("未选") || body.contains("不在名单") || body.contains("无权限") || body.contains("不是该课程") ->
            CanvasSignStatus.NOT_ENROLLED to "该账号未选修此课程"
        lower.contains("iam.tongji.edu.cn") || lower.contains("ids.tongji.edu.cn") || body.contains("统一身份认证") || httpCode == 401 ->
            CanvasSignStatus.CREDENTIAL_EXPIRED to "凭证已失效，需重新登录"
        httpCode in 200..299 && body.isNotBlank() ->
            CanvasSignStatus.FAILED to "响应未包含明确成功提示 (HTTP $httpCode)"
        else ->
            CanvasSignStatus.FAILED to "请求异常 (HTTP $httpCode)"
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

    suspend fun signOne(account: CanvasAccount, qrUrl: String): CanvasSignResult = withContext(Dispatchers.IO) {
        try {
            val req = Request.Builder()
                .url(qrUrl.trim())
                .header("Cookie", normalizeCanvasCookie(account.accessToken))
                .header("User-Agent", CANVAS_UA)
                .header("Accept", "text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8")
                .get()
                .build()

            statelessClient.newCall(req).execute().use { resp ->
                val code = resp.code
                val location = resp.header("Location")
                val body = resp.body?.string().orEmpty()
                val (status, detail) = parseSignInResponse(code, location, body)
                CanvasSignResult(
                    accountId = account.id,
                    displayName = account.displayName,
                    status = status,
                    detail = detail,
                    httpCode = code
                )
            }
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
     * 在线校验 Cookie 是否有效（探测同济 Canvas 个人信息接口）。
     */
    suspend fun verifyCookie(cookie: String): Pair<Boolean, String> = withContext(Dispatchers.IO) {
        try {
            val req = Request.Builder()
                .url("https://courses.tongji.edu.cn/api/users/current")
                .header("Cookie", normalizeCanvasCookie(cookie))
                .header("User-Agent", CANVAS_UA)
                .get()
                .build()
            statelessClient.newCall(req).execute().use { resp ->
                if (resp.code in 200..299) {
                    val body = resp.body?.string().orEmpty()
                    val obj = runCatching { JSONObject(body) }.getOrNull()
                    val name = obj?.optString("name").orEmpty()
                    val userNo = obj?.optString("user_no").orEmpty()
                    if (name.isNotBlank()) {
                        true to if (userNo.isNotBlank()) "$name($userNo)" else name
                    } else {
                        true to "凭证有效"
                    }
                } else {
                    false to "凭证已失效 (HTTP ${resp.code})"
                }
            }
        } catch (e: Exception) {
            false to "校验失败：${e.message ?: "网络异常"}"
        }
    }
}
