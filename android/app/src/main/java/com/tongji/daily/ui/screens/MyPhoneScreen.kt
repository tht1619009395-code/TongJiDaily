package com.tongji.daily.ui.screens

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Smartphone
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.core.AndroidDeviceInspector
import com.tongji.daily.core.formatBytesToGb
import com.tongji.daily.core.formatRamBytesToGib
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.GlassActionPill
import com.tongji.daily.ui.components.ImmersiveAtmosphere
import com.tongji.daily.ui.components.NavActionButton
import com.tongji.daily.ui.components.SectionHeader
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors
import kotlinx.coroutines.delay
import java.util.Locale
import kotlin.math.abs

@Composable
fun MyPhoneScreen(vm: AppStateViewModel, onBack: () -> Unit) {
    val context = LocalContext.current
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    var info by remember { mutableStateOf(AndroidDeviceInspector.collect(context)) }
    var liveMonitor by remember { mutableStateOf(true) }

    LaunchedEffect(liveMonitor) {
        while (liveMonitor) {
            delay(2000L)
            info = AndroidDeviceInspector.collect(context)
        }
    }

    val powerWatts = remember(info.batteryVoltageV, info.batteryCurrentMa) {
        val v = info.batteryVoltageV.toDoubleOrNull() ?: 0.0
        if (v > 0.0 && info.batteryCurrentMa != 0) {
            abs(v * info.batteryCurrentMa / 1000.0)
        } else 0.0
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
            TopNavBar(title = "我的手机", subtitle = if (liveMonitor) "2 秒极客实时遥测中" else "实时硬件与系统状态", onBack = onBack) {
                GlassActionPill(
                    label = if (liveMonitor) "监控中" else "已暂停",
                    tint = if (liveMonitor) colors.success else colors.textSecondary,
                    bgColor = if (liveMonitor) colors.successSoft else colors.innerBg,
                    height = 34.dp
                ) {
                    liveMonitor = !liveMonitor
                }
                NavActionButton(Icons.Rounded.ContentCopy, "复制参数", colors.accent) {
                val summary = buildString {
                    appendLine("设备型号：${info.brand} ${info.model} (${info.deviceCode})")
                    appendLine("处理器：${info.chipName} (${info.cpuCores} 核 · 最高 ${info.cpuMaxFreqGhz})")
                    appendLine("运行内存：${info.ramTierGb} GB（实测 ${formatRamBytesToGib(info.ramTotalBytes)}，可用 ${formatRamBytesToGib(info.ramAvailBytes)}）")
                    appendLine("机身存储：${info.storageTierLabel}（分区总计 ${formatBytesToGb(info.storageTotalBytes)}，剩余 ${formatBytesToGb(info.storageFreeBytes)}）")
                    appendLine("电池信息：${if (info.batteryDesignMah > 0) "${info.batteryDesignMah} mAh · " else ""}当前 ${info.batterySoc}% · ${info.chargingStatusText} · ${info.batteryTempC}°C")
                    appendLine("屏幕规格：${info.screenResolution} · ${info.screenRefreshRate} Hz · ${info.screenDpi} DPI")
                    appendLine("系统版本：${info.androidVersion} (API ${info.sdkInt})")
                }
                val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                cm.setPrimaryClip(ClipData.newPlainText("MyPhone", summary))
                Toast.makeText(context, "已复制手机基础信息", Toast.LENGTH_SHORT).show()
            }
        }

        LazyColumn(
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            // 1. 顶部设备概览英雄卡 + 2x2 速览
            item {
                TongjiCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(
                            modifier = Modifier
                                .size(54.dp)
                                .clip(RoundedCornerShape(16.dp))
                                .background(colors.accentSoft),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(Icons.Rounded.Smartphone, null, tint = colors.accent, modifier = Modifier.size(28.dp))
                        }
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    info.brand.uppercase(),
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = colors.accent,
                                    modifier = Modifier.clip(RoundedCornerShape(6.dp)).background(colors.accentSoft).padding(horizontal = 6.dp, vertical = 2.dp)
                                )
                                Text(info.deviceCode, fontSize = 12.sp, color = colors.textSecondary)
                            }
                            Text(info.model, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                            Text("${info.androidVersion} · API ${info.sdkInt} · 更新于 ${info.refreshedAt}", fontSize = 11.sp, color = colors.textSecondary)
                        }
                    }

                    Spacer(Modifier.height(14.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                        SpecTile("处理器", info.chipName, "${info.cpuCores} 核 · ${info.cpuMaxFreqGhz}", Modifier.weight(1f))
                        SpecTile("运行内存", "${info.ramTierGb} GB", "可用 ${formatRamBytesToGib(info.ramAvailBytes)}", Modifier.weight(1f))
                    }
                    Spacer(Modifier.height(10.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                        SpecTile("机身存储", info.storageTierLabel, "剩余 ${formatBytesToGb(info.storageFreeBytes)}", Modifier.weight(1f))
                        SpecTile(
                            "电池容量",
                            if (info.batteryDesignMah > 0) "${info.batteryDesignMah} mAh" else "${info.batterySoc}%",
                            "当前 ${info.batterySoc}% · ${info.batteryTempC}°C",
                            Modifier.weight(1f)
                        )
                    }
                }
            }

            // 2. 处理器与架构
            item {
                TongjiCard {
                    SectionHeader("处理器与性能", "系统实测")
                    KeyValueRow("处理器名称", info.chipName, highlight = true)
                    HorizontalDivider(color = colors.border)
                    KeyValueRow("原始 SoC 代号", info.rawSocModel.ifBlank { "--" })
                    HorizontalDivider(color = colors.border)
                    KeyValueRow("CPU 核心与最高频", "${info.cpuCores} 核心 · ${info.cpuMaxFreqGhz}")
                    HorizontalDivider(color = colors.border)
                    KeyValueRow("指令集架构", info.abiList)
                }
            }

            // 3. 内存与存储进度条
            item {
                TongjiCard {
                    SectionHeader("内存与存储", "实时监控")
                    Column(
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(colors.innerBg).padding(12.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Row {
                            Text("运行内存 (RAM) · 标称 ${info.ramTierGb} GB", fontSize = 13.sp, fontWeight = FontWeight.Medium, color = colors.textPrimary, modifier = Modifier.weight(1f))
                            Text("已用 ${info.ramUsedPercent}%", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = colors.accent)
                        }
                        LinearProgressIndicator(
                            progress = { info.ramUsedPercent / 100f },
                            modifier = Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(3.dp)),
                            color = colors.accent,
                            trackColor = colors.border,
                            gapSize = 0.dp,
                            drawStopIndicator = {}
                        )
                        Row {
                            Text("实测总计 ${formatRamBytesToGib(info.ramTotalBytes)}", fontSize = 11.sp, color = colors.textSecondary, modifier = Modifier.weight(1f))
                            Text("可用 ${formatRamBytesToGib(info.ramAvailBytes)}", fontSize = 11.sp, color = colors.textSecondary)
                        }
                    }

                    Spacer(Modifier.height(10.dp))
                    Column(
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(colors.innerBg).padding(12.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Row {
                            Text("机身存储 (ROM) · 标称 ${info.storageTierLabel}", fontSize = 13.sp, fontWeight = FontWeight.Medium, color = colors.textPrimary, modifier = Modifier.weight(1f))
                            Text("已用 ${info.storageUsedPercent}%", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = colors.success)
                        }
                        LinearProgressIndicator(
                            progress = { info.storageUsedPercent / 100f },
                            modifier = Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(3.dp)),
                            color = if (info.storageUsedPercent >= 88) colors.danger else colors.success,
                            trackColor = colors.border,
                            gapSize = 0.dp,
                            drawStopIndicator = {}
                        )
                        Row {
                            Text("分区总计 ${formatBytesToGb(info.storageTotalBytes)}", fontSize = 11.sp, color = colors.textSecondary, modifier = Modifier.weight(1f))
                            Text("剩余 ${formatBytesToGb(info.storageFreeBytes)}", fontSize = 11.sp, color = colors.textSecondary)
                        }
                    }
                }
            }

            // 4. 电池与充电
            item {
                TongjiCard {
                    SectionHeader("电池与充电", "${info.batterySoc}% · ${info.chargingStatusText}")
                    LinearProgressIndicator(
                        progress = { info.batterySoc / 100f },
                        modifier = Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(3.dp)),
                        color = if (info.batterySoc <= 20) colors.danger else colors.success,
                        trackColor = colors.border,
                        gapSize = 0.dp,
                        drawStopIndicator = {}
                    )
                    Spacer(Modifier.height(8.dp))
                    if (info.batteryDesignMah > 0) {
                        KeyValueRow("电池容量（设计/估算值）", "${info.batteryDesignMah} mAh", highlight = true)
                        HorizontalDivider(color = colors.border)
                    }
                    KeyValueRow("供电方式", info.pluggedTypeText)
                    HorizontalDivider(color = colors.border)
                    KeyValueRow("电池健康状态", info.healthStatusText)
                    HorizontalDivider(color = colors.border)
                    KeyValueRow("实时温度 / 电压", "${info.batteryTempC} °C · ${info.batteryVoltageV} V")
                    if (info.batteryCurrentMa != 0) {
                        HorizontalDivider(color = colors.border)
                        KeyValueRow(
                            "实时电流 / 估算功率",
                            "${info.batteryCurrentMa} mA · ${String.format(Locale.US, "%.2f", powerWatts)} W",
                            highlight = true
                        )
                    }
                    HorizontalDivider(color = colors.border)
                    KeyValueRow("电芯类型", info.batteryTechnology)
                }
            }

            // 5. 屏幕与系统内核
            item {
                TongjiCard {
                    SectionHeader("屏幕与系统")
                    KeyValueRow("屏幕分辨率", info.screenResolution)
                    HorizontalDivider(color = colors.border)
                    KeyValueRow("刷新率 / 像素密度", "${info.screenRefreshRate} Hz · ${info.screenDpi} DPI")
                    HorizontalDivider(color = colors.border)
                    KeyValueRow("系统版本", "${info.androidVersion} (API ${info.sdkInt})")
                    HorizontalDivider(color = colors.border)
                    KeyValueRow("安全补丁级别", info.securityPatch)
                    HorizontalDivider(color = colors.border)
                    KeyValueRow("Linux 内核版本", info.kernelVersion)
                }
            }
        }
        }
    }
}

@Composable
private fun SpecTile(label: String, value: String, sub: String, modifier: Modifier = Modifier) {
    val colors = LocalTongjiColors.current
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(14.dp))
            .background(colors.innerBg)
            .border(0.6.dp, colors.border, RoundedCornerShape(14.dp))
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(3.dp)
    ) {
        Text(label, fontSize = 11.sp, color = colors.textSecondary)
        Text(value, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(sub, fontSize = 11.sp, color = colors.accent, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun KeyValueRow(label: String, value: String, highlight: Boolean = false) {
    val colors = LocalTongjiColors.current
    Row(
        modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(label, fontSize = 13.sp, color = colors.textSecondary)
        Spacer(Modifier.width(12.dp))
        Text(
            text = value,
            fontSize = 13.sp,
            fontWeight = if (highlight) FontWeight.SemiBold else FontWeight.Normal,
            color = if (highlight) colors.accent else colors.textPrimary,
            textAlign = TextAlign.End,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f)
        )
    }
}
