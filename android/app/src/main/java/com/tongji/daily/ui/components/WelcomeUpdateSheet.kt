package com.tongji.daily.ui.components

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.BuildConfig
import com.tongji.daily.R
import com.tongji.daily.ui.theme.LocalTongjiColors

data class ReleaseHighlightItem(val badge: String, val title: String, val detail: String)
data class ReleaseLogEntryItem(
    val versionTag: String,
    val dateLabel: String,
    val headline: String,
    val highlights: List<ReleaseHighlightItem>
)

val ANDROID_RELEASE_LOGS: List<ReleaseLogEntryItem> = listOf(
    ReleaseLogEntryItem(
        versionTag = "V2.0.4",
        dateLabel = "2026-12-25",
        headline = "鸿蒙同款液态玻璃重置 · Canvas 网页登录抓取 · 1系统导入",
        highlights = listOf(
            ReleaseHighlightItem(
                "网页抓包",
                "新增 Canvas 网页登录一键抓取 Cookie",
                "内置清理旧会话的独立 WebView 登录流程，适配 2026-12 同济 Canvas 三段式 rollCallToken、偶发 HTTP 404 {} 阶梯重试与凭证失效精准识别，并支持全检、分组与编辑。"
            ),
            ReleaseHighlightItem(
                "液态玻璃",
                "1:1 对齐鸿蒙版 Apple 级液态玻璃与曜石深色",
                "全页面接入无缝星云流体光景、通透液态玻璃卡片与底部绝对居中透明悬浮胶囊 Dock。"
            ),
            ReleaseHighlightItem(
                "1系统导入",
                "内置同济 1 系统三层课表 & 考试自动提取引擎",
                "登录 1.tongji.edu.cn 打开我的课表/我的考试后点击底部「提取课表/提取考试」，一键导入并支持写入系统日历。"
            ),
            ReleaseHighlightItem(
                "个性定制",
                "自定义相册头像、专注统计与双端统一体验",
                "支持相册选图及 5 款角色预设头像、绩点从课表导入、专注番茄钟统计与屏幕常亮、高清班车图双指缩放与 2 秒实时硬件监控。"
            )
        )
    ),
    ReleaseLogEntryItem(
        versionTag = "V2.0.0",
        dateLabel = "2026-12-20",
        headline = "MIT 纯自研双端统一架构",
        highlights = listOf(
            ReleaseHighlightItem("纯自研", "无自建后端 · 硬件级安全加密", "采用 Android Keystore (AES-256-GCM) 与纯本地架构，双端共享同一版本号与数据格式。")
        )
    )
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WelcomeUpdateModal(onDismiss: () -> Unit) {
    val colors = LocalTongjiColors.current
    var showHistory by remember { mutableStateOf(false) }
    val current = ANDROID_RELEASE_LOGS.first()
    val history = ANDROID_RELEASE_LOGS.drop(1)

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = if (colors.isDark) Color(0xF5141C2B) else Color(0xF7F5F9FF)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(horizontal = 20.dp, vertical = 6.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Box(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier.fillMaxWidth().padding(top = 4.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Image(
                        painter = painterResource(R.drawable.app_icon_round),
                        contentDescription = "同济绳网",
                        modifier = Modifier
                            .size(68.dp)
                            .shadow(10.dp, RoundedCornerShape(19.dp))
                            .clip(RoundedCornerShape(19.dp))
                            .border(1.2.dp, if (colors.isDark) Color(0x59B8DAFF) else Color.White, RoundedCornerShape(19.dp))
                    )
                    Text(
                        text = "欢迎来到「同济绳网」V${BuildConfig.VERSION_NAME}",
                        fontSize = 20.sp,
                        fontWeight = FontWeight.Bold,
                        color = colors.textPrimary,
                        textAlign = TextAlign.Center
                    )
                    Text(
                        text = current.headline,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        color = colors.accent,
                        textAlign = TextAlign.Center,
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(colors.accentSoft)
                            .padding(horizontal = 12.dp, vertical = 4.dp)
                    )
                }

                Box(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .size(32.dp)
                        .clip(CircleShape)
                        .background(colors.innerBg)
                        .border(0.6.dp, colors.border, CircleShape)
                        .clickable { onDismiss() },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Close, contentDescription = "关闭", tint = colors.textSecondary, modifier = Modifier.size(16.dp))
                }
            }

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(max = 330.dp)
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                current.highlights.forEach { item ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(15.dp))
                            .background(if (colors.isDark) Color(0x451C2C46) else Color(0xCCFFFFFF))
                            .border(0.7.dp, if (colors.isDark) Color(0x2EB8D8FF) else Color(0xE0FFFFFF), RoundedCornerShape(15.dp))
                            .padding(12.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                        verticalAlignment = Alignment.Top
                    ) {
                        Text(
                            text = item.badge,
                            fontSize = 10.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color.White,
                            modifier = Modifier
                                .clip(RoundedCornerShape(9.dp))
                                .background(colors.accentSolid)
                                .padding(horizontal = 8.dp, vertical = 4.dp)
                        )
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Text(item.title, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                            Text(item.detail, fontSize = 12.sp, lineHeight = 18.sp, color = colors.textSecondary)
                        }
                    }
                }

                if (history.isNotEmpty()) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(colors.accentSoft)
                            .clickable { showHistory = !showHistory }
                            .padding(vertical = 8.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = if (showHistory) "收起历史版本日志" else "查看历史版本记录 (${history.size})",
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = colors.accent
                        )
                    }
                    if (showHistory) {
                        history.forEach { log ->
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(colors.innerBg)
                                    .border(0.6.dp, colors.border, RoundedCornerShape(14.dp))
                                    .padding(12.dp),
                                verticalArrangement = Arrangement.spacedBy(5.dp)
                            ) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Text(log.versionTag, fontSize = 12.5.sp, fontWeight = FontWeight.Bold, color = colors.accent)
                                    Text(
                                        " · ${log.headline}",
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Medium,
                                        color = colors.textPrimary,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.weight(1f)
                                    )
                                    Text(log.dateLabel, fontSize = 10.5.sp, color = colors.textSecondary)
                                }
                                log.highlights.forEach { h ->
                                    Text("• ${h.title}：${h.detail}", fontSize = 11.5.sp, lineHeight = 17.sp, color = colors.textSecondary)
                                }
                            }
                        }
                    }
                }
            }

            Button(
                onClick = onDismiss,
                modifier = Modifier.fillMaxWidth().height(48.dp),
                shape = RoundedCornerShape(16.dp),
                colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid)
            ) {
                Text("开启全新体验", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Color.White)
            }
            Spacer(Modifier.height(10.dp))
        }
    }
}
