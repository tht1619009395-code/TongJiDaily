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
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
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
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors

private const val GITHUB_OWNER = "tht1619009395-code"
private const val GITHUB_PROFILE = "https://github.com/tht1619009395-code"
private const val GITHUB_REPO = "https://github.com/tht1619009395-code/TongJiDaily"
private const val CONTACT_QQ = "1619009395"

@Composable
fun AboutScreen(
    onBack: () -> Unit,
    onOpenWeb: (title: String, url: String) -> Unit
) {
    val context = LocalContext.current
    val colors = LocalTongjiColors.current

    fun copyText(value: String, msg: String) {
        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText("TongJiDaily", value))
        Toast.makeText(context, msg, Toast.LENGTH_SHORT).show()
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
    ) {
        TopNavBar(title = "关于「同济绳网」", onBack = onBack)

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
                        // 开发者、项目地址与 QQ 交流卡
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
                            "致谢上游开源作者：Your-USTC/DailyNic_HMOS (GPLv3) 与 mmmlllnnn/TongJi_Canvas",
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
                                "GPLv3 开源许可",
                                fontSize = 12.sp,
                                color = colors.accent,
                                textDecoration = TextDecoration.Underline,
                                modifier = Modifier.clickable {
                                    onOpenWeb("GPLv3 开源许可", "file:///android_asset/OpenSourceLicense.html")
                                }
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun HelpScreen(onBack: () -> Unit) {
    val colors = LocalTongjiColors.current
    val faqs = listOf(
        "如何导入 BatchTJ / TongJi_Canvas 签到账号？" to
            "复制 BatchTJ 导出的 JSON（{\"users\":[...]}）或单条 _canvas_middle_session，进入「Canvas 签到」点击右上角粘贴图标即可一键批量导入，格式与鸿蒙版、iOS 版 100% 互通。",
        "如何快速切换深色模式？" to
            "在「设置」顶部即可一键切换「浅色 / 深色 / 跟随系统」，内置校园网页也会自动跟随深色模式。",
        "账号密码和 Cookie 安全吗？" to
            "本应用完全本地运行、无自建后端服务器。同济统一身份认证账号密码与 Canvas Cookie 均通过 Android Keystore（AES-256-GCM）加密存储于本机。",
        "换机时如何迁移课表与待办？" to
            "在「设置 → 数据备份与恢复」中一键导出 .zip 归档包，在新手机上选择该备份文件导入即可完整恢复。"
    )

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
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
