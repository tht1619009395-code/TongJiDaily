package com.tongji.daily.ui.screens

import android.annotation.SuppressLint
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.webkit.CookieManager
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.DesktopWindows
import androidx.compose.material.icons.rounded.Link
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.webkit.WebSettingsCompat
import androidx.webkit.WebViewFeature
import com.tongji.daily.core.CanvasAccount
import com.tongji.daily.core.CanvasBatchClient
import com.tongji.daily.core.TONGJI_EXAM_EXTRACT_JS
import com.tongji.daily.core.TONGJI_NETWORK_HOOK_JS
import com.tongji.daily.core.TONGJI_SCHEDULE_EXTRACT_JS
import com.tongji.daily.core.normalizeCanvasCookie
import com.tongji.daily.core.parseTongjiExamArray
import com.tongji.daily.core.parseTongjiTimetableArray
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.GlassActionPill
import com.tongji.daily.ui.components.NavActionButton
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject

private const val DESKTOP_UA =
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/139.0.0.0 Safari/537.36"
private const val MOBILE_UA =
    "Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/139.0.0.0 Mobile Safari/537.36"

private fun buildIamAutoFillJs(uid: String, pwd: String): String {
    val safeUid = JSONObject.quote(uid)
    val safePwd = JSONObject.quote(pwd)
    return """
        (function(){
          try {
            function setVal(el, v){
              if(!el) return;
              var desc = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value');
              if(desc && desc.set) { desc.set.call(el, v); } else { el.value = v; }
              el.dispatchEvent(new Event('input', {bubbles:true}));
              el.dispatchEvent(new Event('change', {bubbles:true}));
            }
            var u = document.querySelector('#username, input[name="username"], input[placeholder*="学号"], input[type="text"]');
            var p = document.querySelector('#password, input[name="password"], input[type="password"]');
            if(u && !u.value) setVal(u, $safeUid);
            if(p && !p.value) setVal(p, $safePwd);
          } catch(e) {}
        })();
    """.trimIndent()
}

private class TongjiExtractJsBridge(
    private val onPayload: (String) -> Unit
) {
    @JavascriptInterface
    fun onExtractResult(payloadJson: String) {
        Handler(Looper.getMainLooper()).post {
            onPayload(payloadJson)
        }
    }
}

/**
 * 1:1 对齐鸿蒙版 CampusWebPage.ets：
 * - 支持 extractMode = "none" | "canvas_cookie" | "schedule" | "exam"
 * - canvas_cookie 模式自动清理旧 WebView Cookie、支持统一身份认证登录后一键捕获并验活 _canvas_middle_session
 * - schedule / exam 模式内置同济 1 系统三层提取引擎（被动捕获 + 同源接口 + ElementUI 表格兜底）
 * - 底部内置液态玻璃浏览器工具栏（后退 / 前进 / 刷新 / 手机↔电脑版 UA / 复制链接）
 */
@SuppressLint("SetJavaScriptEnabled")
@Composable
fun WebViewScreen(
    vm: AppStateViewModel,
    initialTitle: String,
    initialUrl: String,
    extractMode: String = "none",
    onBack: () -> Unit
) {
    val context = LocalContext.current
    val colors = LocalTongjiColors.current
    val scope = rememberCoroutineScope()
    val settings by vm.settings.collectAsState()
    val studentId by vm.studentId.collectAsState()
    val canvasAccounts by vm.canvasAccounts.collectAsState()

    val isLocalDoc = initialUrl.startsWith("file:///android_asset/")
    var webViewRef by remember { mutableStateOf<WebView?>(null) }
    var pageTitle by remember { mutableStateOf(initialTitle) }
    var currentUrl by remember { mutableStateOf(initialUrl) }
    var progress by remember { mutableIntStateOf(0) }
    var firstPainted by remember { mutableStateOf(isLocalDoc) }
    var extracting by remember { mutableStateOf(false) }
    var desktopMode by remember {
        mutableStateOf(initialUrl.contains("1.tongji.edu.cn") && extractMode != "canvas_cookie")
    }

    val hostLabel = remember(currentUrl) {
        if (isLocalDoc) "本地离线文档"
        else Regex("^https?://([^/?#]+)").find(currentUrl)?.groupValues?.getOrNull(1) ?: currentUrl
    }

    fun handleExtractPayload(payloadJson: String) {
        extracting = false
        runCatching {
            val obj = JSONObject(payloadJson)
            val mode = obj.optString("mode", extractMode)
            if (mode == "exam" || extractMode == "exam") {
                val arr = obj.optJSONArray("exams") ?: JSONArray()
                val exams = parseTongjiExamArray(arr)
                if (exams.isEmpty()) {
                    Toast.makeText(context, "暂未检测到考试数据，请在同济 1 系统内打开「我的考试 / 排考查询」后再点提取", Toast.LENGTH_LONG).show()
                } else {
                    vm.replaceExams(exams)
                    Toast.makeText(context, "成功从 1 系统导入 ${exams.size} 场考试安排！", Toast.LENGTH_SHORT).show()
                    onBack()
                }
            } else {
                val arr = obj.optJSONArray("courses") ?: JSONArray()
                val courses = parseTongjiTimetableArray(arr)
                if (courses.isEmpty()) {
                    Toast.makeText(context, "暂未检测到课程表，请在同济 1 系统内打开「我的课表」后再点提取", Toast.LENGTH_LONG).show()
                } else {
                    vm.replaceCourses(courses)
                    Toast.makeText(context, "成功从 1 系统导入 ${courses.size} 条课程记录！", Toast.LENGTH_SHORT).show()
                    onBack()
                }
            }
        }.onFailure {
            Toast.makeText(context, "解析页面数据失败，请刷新页面后重试", Toast.LENGTH_SHORT).show()
        }
    }

    fun startTongjiExtract(mode: String) {
        if (extracting) return
        val wv = webViewRef ?: return
        val liveUrl = wv.url ?: currentUrl
        if (!liveUrl.contains("1.tongji.edu.cn")) {
            Toast.makeText(context, "请先完成同济统一身份认证登录，进入 1.tongji.edu.cn 后再点击提取", Toast.LENGTH_LONG).show()
            return
        }
        extracting = true
        val script = if (mode == "exam") TONGJI_EXAM_EXTRACT_JS else TONGJI_SCHEDULE_EXTRACT_JS
        wv.evaluateJavascript(script, null)
    }

    fun captureCanvasCookie() {
        if (extracting) return
        extracting = true
        scope.launch {
            try {
                val cm = CookieManager.getInstance()
                cm.flush()
                val rawCanvas = cm.getCookie("https://canvas.tongji.edu.cn").orEmpty()
                val rawCourses = cm.getCookie("https://courses.tongji.edu.cn").orEmpty()
                val rawCurrent = cm.getCookie(currentUrl).orEmpty()
                val normalized = normalizeCanvasCookie(rawCanvas)
                    .ifBlank { normalizeCanvasCookie(rawCourses) }
                    .ifBlank { normalizeCanvasCookie(rawCurrent) }
                if (normalized.isBlank()) {
                    Toast.makeText(context, "尚未检测到 Canvas 登录态，请先完成统一身份认证待跳转完成", Toast.LENGTH_LONG).show()
                    extracting = false
                    return@launch
                }
                val (ok, msg) = CanvasBatchClient.verifyCookie(normalized)
                if (!ok) {
                    Toast.makeText(context, "捕获到的会话暂未通过校验：$msg", Toast.LENGTH_LONG).show()
                    extracting = false
                    return@launch
                }
                val displayName = if (msg.isNotBlank() && msg != "凭证有效") {
                    msg
                } else {
                    "Canvas 账号 ${canvasAccounts.size + 1}"
                }
                vm.upsertCanvasAccount(
                    CanvasAccount(
                        displayName = displayName,
                        accessToken = normalized,
                        selected = true,
                        pinned = false,
                        groupName = "默认分组"
                    )
                )
                Toast.makeText(context, "成功捕获并加密保存：$displayName", Toast.LENGTH_SHORT).show()
                extracting = false
                onBack()
            } catch (e: Exception) {
                extracting = false
                Toast.makeText(context, "抓取 Cookie 失败：${e.message ?: "请确认已完成统一身份认证"}", Toast.LENGTH_LONG).show()
            }
        }
    }

    val bridge = remember { TongjiExtractJsBridge(::handleExtractPayload) }

    BackHandler {
        val wv = webViewRef
        if (!settings.webBackPressHome && !isLocalDoc && wv != null && wv.canGoBack()) {
            wv.goBack()
        } else {
            onBack()
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
    ) {
        TopNavBar(title = pageTitle, subtitle = hostLabel, solidBg = true, onBack = onBack) {
            if (!isLocalDoc) {
                NavActionButton(
                    icon = Icons.Rounded.Refresh,
                    contentDescription = "刷新",
                    tint = colors.textPrimary
                ) {
                    webViewRef?.reload()
                }
            }
        }

        if (progress in 1..99) {
            LinearProgressIndicator(
                progress = { progress / 100f },
                modifier = Modifier.fillMaxWidth().height(2.5.dp),
                color = colors.accent,
                trackColor = Color.Transparent,
                gapSize = 0.dp,
                drawStopIndicator = {}
            )
        }

        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
            AndroidView(
                factory = { ctx ->
                    val cookieMgr = CookieManager.getInstance()
                    cookieMgr.setAcceptCookie(true)
                    if (extractMode == "canvas_cookie") {
                        cookieMgr.removeAllCookies(null)
                        cookieMgr.flush()
                    }
                    WebView(ctx).apply {
                        cookieMgr.setAcceptThirdPartyCookies(this, true)
                        setBackgroundColor(if (colors.isDark) 0xFF0A0E17.toInt() else 0xFFECF3FC.toInt())
                        addJavascriptInterface(bridge, "tjExtractBridge")
                        this.settings.apply {
                            javaScriptEnabled = true
                            domStorageEnabled = true
                            databaseEnabled = true
                            mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW
                            useWideViewPort = true
                            loadWithOverviewMode = true
                            builtInZoomControls = true
                            displayZoomControls = false
                            userAgentString = if (desktopMode) DESKTOP_UA else MOBILE_UA
                        }
                        if (WebViewFeature.isFeatureSupported(WebViewFeature.ALGORITHMIC_DARKENING)) {
                            WebSettingsCompat.setAlgorithmicDarkeningAllowed(this.settings, true)
                        }

                        webViewClient = object : WebViewClient() {
                            override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                                val u = request?.url?.toString().orEmpty()
                                return !(u.startsWith("http://") || u.startsWith("https://") || u.startsWith("file://"))
                            }

                            override fun onPageStarted(view: WebView?, url: String?, favicon: android.graphics.Bitmap?) {
                                val u = url.orEmpty()
                                if (u.isNotBlank()) currentUrl = u
                                if (u.contains("1.tongji.edu.cn")) {
                                    view?.evaluateJavascript(TONGJI_NETWORK_HOOK_JS, null)
                                }
                            }

                            override fun onPageFinished(view: WebView?, url: String?) {
                                firstPainted = true
                                val curUrl = url.orEmpty()
                                if (curUrl.isNotBlank()) currentUrl = curUrl
                                if (curUrl.contains("1.tongji.edu.cn")) {
                                    view?.evaluateJavascript(TONGJI_NETWORK_HOOK_JS, null)
                                }
                                if ((curUrl.contains("iam.tongji.edu.cn") || curUrl.contains("ids.tongji.edu.cn")) && studentId.isNotBlank()) {
                                    val pwd = vm.loadUnifiedPassword()
                                    if (pwd.isNotBlank()) {
                                        view?.evaluateJavascript(buildIamAutoFillJs(studentId, pwd), null)
                                    }
                                }
                            }
                        }

                        webChromeClient = object : WebChromeClient() {
                            override fun onProgressChanged(view: WebView?, newProgress: Int) {
                                progress = newProgress
                                if (newProgress >= 70) firstPainted = true
                            }

                            override fun onReceivedTitle(view: WebView?, title: String?) {
                                if (!title.isNullOrBlank() && !title.startsWith("http") && extractMode == "none") {
                                    pageTitle = title
                                }
                            }
                        }

                        loadUrl(initialUrl)
                        webViewRef = this
                    }
                },
                modifier = Modifier.fillMaxSize()
            )

            if (!firstPainted) {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(colors.pageBg),
                    contentAlignment = Alignment.Center
                ) {
                    Column(
                        modifier = Modifier
                            .clip(RoundedCornerShape(22.dp))
                            .background(colors.cardBg)
                            .border(0.8.dp, colors.border, RoundedCornerShape(22.dp))
                            .padding(horizontal = 32.dp, vertical = 26.dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        CircularProgressIndicator(color = colors.accent, modifier = Modifier.size(34.dp))
                        Spacer(Modifier.height(14.dp))
                        Text(pageTitle, fontSize = 16.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                        Spacer(Modifier.height(4.dp))
                        Text(hostLabel, fontSize = 12.sp, color = colors.accent)
                    }
                }
            }
        }

        // 专项提取浮条（1:1 对齐鸿蒙 CampusWebPage.ets：课表 / 考试 / Canvas Cookie）
        if (extractMode != "none") {
            HorizontalDivider(color = colors.border)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(if (colors.isDark) Color(0xE6131B2B) else Color(0xF5FFFFFF))
                    .padding(horizontal = 14.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text(
                    text = when (extractMode) {
                        "schedule" -> "登录 1 系统并打开「我的课表」后点击提取"
                        "exam" -> "登录 1 系统并打开「我的考试」后点击提取"
                        else -> "完成统一身份认证跳转到 Canvas 后点击捕获"
                    },
                    fontSize = 12.sp,
                    color = colors.textSecondary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f)
                )
                GlassActionPill(
                    label = when {
                        extracting -> "提取中..."
                        extractMode == "schedule" -> "提取课表"
                        extractMode == "exam" -> "提取考试"
                        else -> "捕获 Cookie"
                    },
                    icon = Icons.Rounded.CloudDownload,
                    tint = Color.White,
                    bgColor = colors.accentSolid,
                    borderColor = Color.Transparent,
                    height = 36.dp
                ) {
                    when (extractMode) {
                        "schedule" -> startTongjiExtract("schedule")
                        "exam" -> startTongjiExtract("exam")
                        "canvas_cookie" -> captureCanvasCookie()
                    }
                }
            }
        }

        // 底部液态玻璃浏览器工具栏（仅在线网页显示，对齐鸿蒙版）
        if (!isLocalDoc) {
            HorizontalDivider(color = colors.border)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(if (colors.isDark) Color(0xF0131B2B) else Color(0xF7FFFFFF))
                    .navigationBarsPadding()
                    .padding(horizontal = 14.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                GlassActionPill(
                    icon = Icons.AutoMirrored.Rounded.KeyboardArrowLeft,
                    tint = colors.textPrimary,
                    bgColor = colors.innerBg,
                    height = 34.dp
                ) {
                    webViewRef?.let { if (it.canGoBack()) it.goBack() }
                }
                GlassActionPill(
                    icon = Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                    tint = colors.textPrimary,
                    bgColor = colors.innerBg,
                    height = 34.dp
                ) {
                    webViewRef?.let { if (it.canGoForward()) it.goForward() }
                }
                GlassActionPill(
                    icon = Icons.Rounded.Refresh,
                    tint = colors.textPrimary,
                    bgColor = colors.innerBg,
                    height = 34.dp
                ) {
                    webViewRef?.reload()
                }
                Spacer(Modifier.weight(1f))
                GlassActionPill(
                    label = if (desktopMode) "电脑版" else "手机版",
                    icon = if (desktopMode) Icons.Rounded.DesktopWindows else Icons.Rounded.PhoneAndroid,
                    tint = colors.accent,
                    bgColor = colors.accentSoft,
                    height = 34.dp
                ) {
                    desktopMode = !desktopMode
                    webViewRef?.let { wv ->
                        wv.settings.userAgentString = if (desktopMode) DESKTOP_UA else MOBILE_UA
                        wv.reload()
                    }
                    Toast.makeText(context, if (desktopMode) "已切换为电脑版视图" else "已切换为手机版视图", Toast.LENGTH_SHORT).show()
                }
                GlassActionPill(
                    label = "复制",
                    icon = Icons.Rounded.Link,
                    tint = colors.textPrimary,
                    bgColor = colors.innerBg,
                    height = 34.dp
                ) {
                    val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    cm.setPrimaryClip(ClipData.newPlainText("URL", currentUrl))
                    Toast.makeText(context, "已复制当前页面链接", Toast.LENGTH_SHORT).show()
                }
            }
        }
    }
}
