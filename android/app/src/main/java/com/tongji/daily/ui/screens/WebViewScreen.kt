package com.tongji.daily.ui.screens

import android.annotation.SuppressLint
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.DesktopWindows
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.webkit.WebSettingsCompat
import androidx.webkit.WebViewFeature
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors

private const val DESKTOP_UA =
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"

private fun buildIamAutoFillJs(uid: String, pwd: String): String {
    val safeUid = uid.replace("\\", "\\\\").replace("'", "\\'")
    val safePwd = pwd.replace("\\", "\\\\").replace("'", "\\'")
    return """
        (function(){
          function setVal(el, v){
            if(!el) return;
            var setter = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set;
            setter.call(el, v);
            el.dispatchEvent(new Event('input', {bubbles:true}));
            el.dispatchEvent(new Event('change', {bubbles:true}));
          }
          var u = document.querySelector('#username, input[name="username"], input[placeholder*="学号"]');
          var p = document.querySelector('#password, input[name="password"], input[type="password"]');
          if(u && p && !u.value && !p.value){
            setVal(u, '$safeUid');
            setVal(p, '$safePwd');
          }
        })();
    """.trimIndent()
}

@SuppressLint("SetJavaScriptEnabled")
@Composable
fun WebViewScreen(
    vm: AppStateViewModel,
    initialTitle: String,
    initialUrl: String,
    onBack: () -> Unit
) {
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    val studentId by vm.studentId.collectAsState()

    var webViewRef by remember { mutableStateOf<WebView?>(null) }
    var pageTitle by remember { mutableStateOf(initialTitle) }
    var progress by remember { mutableIntStateOf(0) }
    var firstPainted by remember { mutableStateOf(initialUrl.startsWith("file:///android_asset/")) }
    var desktopMode by remember {
        mutableStateOf(initialUrl.contains("1.tongji.edu.cn") || initialUrl.contains("canvas.tongji.edu.cn"))
    }

    val hostLabel = remember(initialUrl) {
        if (initialUrl.startsWith("file:///android_asset/")) "本地离线文档"
        else Regex("^https?://([^/?#]+)").find(initialUrl)?.groupValues?.getOrNull(1) ?: initialUrl
    }

    BackHandler {
        val wv = webViewRef
        if (!settings.webBackPressHome && wv != null && wv.canGoBack()) {
            wv.goBack()
        } else {
            onBack()
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
    ) {
        TopNavBar(title = pageTitle, subtitle = hostLabel, onBack = onBack) {
            if (!initialUrl.startsWith("file:///android_asset/")) {
                IconButton(
                    onClick = {
                        desktopMode = !desktopMode
                        webViewRef?.let { wv ->
                            wv.settings.userAgentString = if (desktopMode) DESKTOP_UA else null
                            wv.reload()
                        }
                    },
                    modifier = Modifier.size(36.dp).clip(CircleShape).background(colors.cardBg)
                ) {
                    Icon(
                        if (desktopMode) Icons.Rounded.DesktopWindows else Icons.Rounded.PhoneAndroid,
                        contentDescription = "切换 UA",
                        tint = colors.accent,
                        modifier = Modifier.size(19.dp)
                    )
                }
                IconButton(
                    onClick = { webViewRef?.reload() },
                    modifier = Modifier.size(36.dp).clip(CircleShape).background(colors.cardBg)
                ) {
                    Icon(Icons.Rounded.Refresh, contentDescription = "刷新", tint = colors.textPrimary, modifier = Modifier.size(19.dp))
                }
            }
        }

        if (progress in 1..99) {
            LinearProgressIndicator(
                progress = { progress / 100f },
                modifier = Modifier.fillMaxWidth().height(3.dp),
                color = colors.accent
            )
        }

        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
            AndroidView(
                factory = { ctx ->
                    WebView(ctx).apply {
                        setBackgroundColor(if (colors.isDark) 0xFF0A0E17.toInt() else 0xFFF2F5FA.toInt())
                        this.settings.apply {
                            javaScriptEnabled = true
                            domStorageEnabled = true
                            databaseEnabled = true
                            mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW
                            useWideViewPort = true
                            loadWithOverviewMode = true
                            builtInZoomControls = true
                            displayZoomControls = false
                            if (desktopMode) userAgentString = DESKTOP_UA
                        }
                        // 全局默认开启网页自动深色模式（对齐鸿蒙 V1.0.27）
                        if (WebViewFeature.isFeatureSupported(WebViewFeature.ALGORITHMIC_DARKENING)) {
                            WebSettingsCompat.setAlgorithmicDarkeningAllowed(this.settings, true)
                        }

                        webViewClient = object : WebViewClient() {
                            override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                                val u = request?.url?.toString().orEmpty()
                                return !(u.startsWith("http://") || u.startsWith("https://") || u.startsWith("file://"))
                            }

                            override fun onPageFinished(view: WebView?, url: String?) {
                                firstPainted = true
                                val curUrl = url.orEmpty()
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
                                if (!title.isNullOrBlank() && !title.startsWith("http")) {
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

            // 首屏同济蓝沉浸过渡遮罩（消除白屏闪瞎）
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
    }
}
