package com.tongji.daily.ui.screens

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.widget.Toast
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.NewReleases
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.BuildConfig
import com.tongji.daily.R
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.GlassActionPill
import com.tongji.daily.ui.components.ImmersiveAtmosphere
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors

private const val GITHUB_OWNER = "tht1619009395-code"
private const val GITHUB_PROFILE = "https://github.com/tht1619009395-code"
private const val GITHUB_REPO = "https://github.com/tht1619009395-code/TongJiDaily"
private const val CONTACT_QQ = "1619009395"

@Composable
fun AboutScreen(
    vm: AppStateViewModel,
    onBack: () -> Unit,
    onOpenWeb: (title: String, url: String) -> Unit,
    onShowChangelog: () -> Unit
) {
    val context = LocalContext.current
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()

    fun copyText(value: String, msg: String) {
        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText("TongJiDaily", value))
        Toast.makeText(context, msg, Toast.LENGTH_SHORT).show()
    }

    Box(modifier = Modifier.fillMaxSize()) {
        ImmersiveAtmosphere(
            immersionLevel = settings.immersionLevel,
            particlesEnabled = settings.particleEnabled
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .navigationBarsPadding()
        ) {
            TopNavBar(title = "关于「同济绳网」", onBack = onBack) {
                GlassActionPill(
                    label = "更新日志",
                    icon = Icons.Rounded.NewReleases,
                    height = 34.dp,
                    onClick = onShowChangelog
                )
            }

            LazyColumn(
                contentPadding = PaddingValues(16.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                item {
                    TongjiCard {
                        Column(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Image(
                                painter = painterResource(R.drawable.app_icon_round),
                                contentDescription = "同济绳网图标",
                                modifier = Modifier
                                    .size(86.dp)
                                    .clip(RoundedCornerShape(22.dp))
                                    .border(1.dp, colors.border, RoundedCornerShape(22.dp))
                            )
                            Spacer(Modifier.height(10.dp))
                            Text("欢迎来到「同济绳网」!", fontSize = 21.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                            Spacer(Modifier.height(4.dp))
                            Text(
                                "TJ Inter-Knot · Android V${BuildConfig.VERSION_NAME}",
                                fontSize = 13.sp,
                                color = colors.accent,
                                fontWeight = FontWeight.Medium
                            )

                            Spacer(Modifier.height(16.dp))
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(colors.innerBg)
                                    .border(0.6.dp, colors.border, RoundedCornerShape(14.dp))
                                    .padding(14.dp),
                                verticalArrangement = Arrangement.spacedBy(10.dp)
                            ) {
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable { onOpenWeb(GITHUB_OWNER, GITHUB_PROFILE) },
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text("开发者 GitHub", fontSize = 13.sp, color = colors.textSecondary, modifier = Modifier.weight(1f))
                                    Text(
                                        GITHUB_OWNER,
                                        fontSize = 14.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = colors.accent,
                                        textDecoration = TextDecoration.Underline
                                    )
                                }
                                HorizontalDivider(color = colors.border)
                                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        Text("项目开源地址", fontSize = 13.sp, color = colors.textSecondary, modifier = Modifier.weight(1f))
                                        Text(
                                            "点击复制",
                                            fontSize = 11.sp,
                                            color = colors.accent,
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(999.dp))
                                                .background(colors.accentSoft)
                                                .clickable { copyText(GITHUB_REPO, "已复制项目地址") }
                                                .padding(horizontal = 8.dp, vertical = 2.dp)
                                        )
                                    }
                                    Text(
                                        GITHUB_REPO,
                                        fontSize = 13.sp,
                                        color = colors.accent,
                                        textDecoration = TextDecoration.Underline,
                                        modifier = Modifier.clickable { onOpenWeb("项目主页", GITHUB_REPO) }
                                    )
                                }
                                HorizontalDivider(color = colors.border)
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable { copyText(CONTACT_QQ, "已复制交流 QQ 号：$CONTACT_QQ") },
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text("交流反馈 QQ", fontSize = 13.sp, color = colors.textSecondary, modifier = Modifier.weight(1f))
                                    Text(CONTACT_QQ, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = colors.textPrimary, modifier = Modifier.padding(end = 8.dp))
                                    Text(
                                        "点击复制",
                                        fontSize = 11.sp,
                                        color = colors.accent,
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(999.dp))
                                            .background(colors.accentSoft)
                                            .padding(horizontal = 8.dp, vertical = 2.dp)
                                    )
                                }
                            }

                            Spacer(Modifier.height(14.dp))
                            Text(
                                "100% 自主研发校园助手 · MIT 协议开源发布",
                                fontSize = 12.sp,
                                color = colors.textSecondary,
                                textAlign = TextAlign.Center
                            )
                            Spacer(Modifier.height(12.dp))
                            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                                Text(
                                    "用户协议 & 隐私政策",
                                    fontSize = 12.sp,
                                    color = colors.accent,
                                    textDecoration = TextDecoration.Underline,
                                    modifier = Modifier.clickable {
                                        onOpenWeb("用户协议 & 隐私政策", "file:///android_asset/TermsOfUse.html")
                                    }
                                )
                                Text(
                                    "MIT 开源许可",
                                    fontSize = 12.sp,
                                    color = colors.accent,
                                    textDecoration = TextDecoration.Underline,
                                    modifier = Modifier.clickable {
                                        onOpenWeb("MIT 开源许可", "file:///android_asset/OpenSourceLicense.html")
                                    }
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun HelpScreen(vm: AppStateViewModel, onBack: () -> Unit) {
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    val faqs = listOf(
        "如何通过网页登录一键获取 Canvas Cookie？" to
            "进入「Canvas 批量签到」，点击顶部蓝色卡片里的「网页登录抓取」，完成同济统一身份认证跳转到 Canvas 页面后，点击底部的「捕获 Cookie」按钮即可自动验活并加密入库。系统每次进入会自动清空旧网页会话，方便连续抓取多位同学账号。",
        "如何导入同济 1 系统课表和考试安排？" to
            "在「同济课表」点击「导入」或在「考试倒计时」点击「1系统导入」，登录 1.tongji.edu.cn 并打开「我的课表 / 我的考试」页面后，点击底部浮条的「提取课表 / 提取考试」即可一键导入。",
        "如何导入 BatchTJ JSON 签到账号？" to
            "复制 BatchTJ、鸿蒙版或 sign.muririn.cn 导出的 JSON（{\"users\":[...]}），点击「粘贴导入」即可一键批量导入并自动去重。",
        "账号密码和 Cookie 安全吗？" to
            "本应用完全本地运行、无自建后端服务器。同济统一身份认证账号密码与 Canvas Cookie 均通过 Android Keystore（AES-256-GCM）加密存储于本机。"
    )

    Box(modifier = Modifier.fillMaxSize()) {
        ImmersiveAtmosphere(
            immersionLevel = settings.immersionLevel,
            particlesEnabled = settings.particleEnabled
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .navigationBarsPadding()
        ) {
            TopNavBar(title = "使用帮助", onBack = onBack)
            LazyColumn(
                contentPadding = PaddingValues(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                items(faqs.size) { idx ->
                    val (q, a) = faqs[idx]
                    TongjiCard {
                        Text(q, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                        Spacer(Modifier.height(6.dp))
                        Text(a, fontSize = 13.sp, lineHeight = 20.sp, color = colors.textSecondary)
                    }
                }
            }
        }
    }
}
