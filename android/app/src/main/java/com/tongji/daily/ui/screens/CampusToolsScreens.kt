package com.tongji.daily.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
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
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.tongji.daily.R
import com.tongji.daily.core.GpaCourseEntry
import com.tongji.daily.core.TongjiGradeLevel
import com.tongji.daily.core.calculateTongjiGpa
import com.tongji.daily.core.currentNowMinutesAndWeekend
import com.tongji.daily.core.getUpcomingBusDepartures
import com.tongji.daily.core.requiredFutureGpa
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.EmptyMascotView
import com.tongji.daily.ui.components.NavActionButton
import com.tongji.daily.ui.components.SectionHeader
import com.tongji.daily.ui.components.SegmentedControl
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors
import kotlinx.coroutines.delay
import java.util.Locale

// ===================== 同济 5.0 绩点计算器 =====================
@Composable
fun GpaCalculatorScreen(vm: AppStateViewModel, onBack: () -> Unit) {
    val colors = LocalTongjiColors.current
    val entries by vm.gpaCourses.collectAsState()
    val summary = remember(entries) { calculateTongjiGpa(entries) }

    var showAdd by remember { mutableStateOf(false) }
    var targetGpaInput by remember { mutableStateOf("4.5") }
    var remainCreditsInput by remember { mutableStateOf("20") }

    val neededGpa = remember(summary, targetGpaInput, remainCreditsInput) {
        val target = targetGpaInput.toDoubleOrNull() ?: return@remember null
        val rem = remainCreditsInput.toDoubleOrNull() ?: return@remember null
        requiredFutureGpa(summary.totalCredits, summary.weightedGpa5, rem, target)
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
            .imePadding()
    ) {
        TopNavBar(title = "同济绩点计算器", subtitle = "官方 5.0 五分制 · 含目标 GPA 反推", onBack = onBack) {
            NavActionButton(Icons.Rounded.Add, "添加课程", colors.accent) { showAdd = true }
        }

        LazyColumn(
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                TongjiCard {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        GpaMetricBox("同济 5.0 均绩", String.format(Locale.US, "%.3f", summary.weightedGpa5), true, Modifier.weight(1.2f))
                        Box(Modifier.width(1.dp).height(38.dp).background(colors.border))
                        GpaMetricBox("标准 4.0", String.format(Locale.US, "%.2f", summary.weightedGpa4), false, Modifier.weight(1f))
                        Box(Modifier.width(1.dp).height(38.dp).background(colors.border))
                        GpaMetricBox("已计学分", String.format(Locale.US, "%.1f", summary.totalCredits), false, Modifier.weight(1f))
                    }
                }
            }

            item {
                TongjiCard {
                    SectionHeader("目标 GPA 反推规划")
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedTextField(
                            value = targetGpaInput,
                            onValueChange = { targetGpaInput = it },
                            label = { Text("目标总绩点 (5.0)", maxLines = 1) },
                            singleLine = true,
                            shape = RoundedCornerShape(12.dp),
                            modifier = Modifier.weight(1f)
                        )
                        OutlinedTextField(
                            value = remainCreditsInput,
                            onValueChange = { remainCreditsInput = it },
                            label = { Text("后续学分", maxLines = 1) },
                            singleLine = true,
                            shape = RoundedCornerShape(12.dp),
                            modifier = Modifier.weight(1f)
                        )
                    }
                    Spacer(Modifier.height(10.dp))
                    val tip = when {
                        neededGpa == null -> "请输入有效数值"
                        neededGpa > 5.0 -> "需要后续均绩 ${String.format(Locale.US, "%.2f", neededGpa)}（超过满绩 5.0，建议调整目标或增加学分）"
                        neededGpa <= 0.0 -> "当前绩点已达标，继续保持即可！"
                        else -> "后续学分需保持平均绩点 ≥ ${String.format(Locale.US, "%.2f", neededGpa)} / 5.0"
                    }
                    Text(
                        text = tip,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = if (neededGpa != null && neededGpa > 5.0) colors.danger else colors.accent,
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(10.dp))
                            .background(if (neededGpa != null && neededGpa > 5.0) colors.dangerSoft else colors.accentSoft)
                            .padding(horizontal = 12.dp, vertical = 9.dp)
                    )
                }
            }

            if (entries.isEmpty()) {
                item {
                    TongjiCard {
                        EmptyMascotView("尚未录入课程成绩\n点击右上角 + 添加课程即可实时计算 5.0 均绩")
                    }
                }
            } else {
                items(entries, key = { it.id }) { e ->
                    TongjiCard(contentPadding = PaddingValues(horizontal = 14.dp, vertical = 12.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(e.name, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text("${e.credits} 学分 · ${e.grade.label}", fontSize = 12.sp, color = colors.textSecondary)
                            }
                            Text(
                                text = String.format(Locale.US, "%.1f", e.grade.gpa5),
                                fontSize = 18.sp,
                                fontWeight = FontWeight.Bold,
                                color = colors.accent,
                                modifier = Modifier.padding(horizontal = 8.dp)
                            )
                            IconButton(onClick = { vm.deleteGpaCourse(e.id) }) {
                                Icon(Icons.Rounded.Delete, contentDescription = "删除", tint = colors.danger, modifier = Modifier.size(19.dp))
                            }
                        }
                    }
                }
            }
        }
    }

    if (showAdd) {
        var name by remember { mutableStateOf("") }
        var credits by remember { mutableStateOf("3.0") }
        var grade by remember { mutableStateOf(TongjiGradeLevel.EXCELLENT) }
        AlertDialog(
            onDismissRequest = { showAdd = false },
            containerColor = colors.cardBg,
            title = { Text("添加课程成绩", fontWeight = FontWeight.Bold) },
            text = {
                Column(
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                    modifier = Modifier.verticalScroll(rememberScrollState())
                ) {
                    OutlinedTextField(value = name, onValueChange = { name = it }, label = { Text("课程名*") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = credits, onValueChange = { credits = it }, label = { Text("学分") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    Text("成绩等级（同济五级制）", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = colors.textSecondary)
                    TongjiGradeLevel.entries.chunked(2).forEach { rowGrades ->
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                            rowGrades.forEach { g ->
                                val active = grade == g
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(if (active) colors.accent else colors.innerBg)
                                        .border(0.7.dp, if (active) colors.accent else colors.border, RoundedCornerShape(10.dp))
                                        .clickable { grade = g }
                                        .padding(vertical = 9.dp, horizontal = 6.dp),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text(
                                        text = "${g.label} (${g.gpa5})",
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = if (active) Color.White else colors.textPrimary,
                                        maxLines = 1
                                    )
                                }
                            }
                            if (rowGrades.size == 1) {
                                Spacer(Modifier.weight(1f))
                            }
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    val cr = credits.toDoubleOrNull() ?: 2.0
                    if (name.isNotBlank() && cr > 0) {
                        vm.upsertGpaCourse(GpaCourseEntry(name = name.trim(), credits = cr, grade = grade))
                        showAdd = false
                    }
                }) { Text("添加", fontWeight = FontWeight.Bold) }
            },
            dismissButton = { TextButton(onClick = { showAdd = false }) { Text("取消") } }
        )
    }
}

@Composable
private fun GpaMetricBox(label: String, value: String, primary: Boolean, modifier: Modifier) {
    val colors = LocalTongjiColors.current
    Column(modifier = modifier, horizontalAlignment = Alignment.CenterHorizontally) {
        Text(label, fontSize = 11.5.sp, color = colors.textSecondary, maxLines = 1)
        Spacer(Modifier.height(3.dp))
        Text(
            text = value,
            fontSize = if (primary) 26.sp else 20.sp,
            fontWeight = FontWeight.Bold,
            color = if (primary) colors.accent else colors.textPrimary,
            maxLines = 1
        )
    }
}

// ===================== 嘉定校区班车实时倒计时与时刻表 =====================
@Composable
fun BusScheduleScreen(onBack: () -> Unit) {
    val colors = LocalTongjiColors.current
    val initial = remember { currentNowMinutesAndWeekend() }
    var fromCampus by remember { mutableStateOf(true) }
    var isWeekend by remember { mutableStateOf(initial.second) }
    var metroIdx by remember { mutableIntStateOf(0) } // 0=全部, 1=11号线, 2=14号线
    val metroOptions = remember { listOf("全部", "11号线", "14号线") }
    var nowMinutes by remember { mutableIntStateOf(initial.first) }
    var previewImageRes by remember { mutableStateOf<Int?>(null) }

    LaunchedEffect(Unit) {
        while (true) {
            delay(30_000L)
            nowMinutes = currentNowMinutesAndWeekend().first
        }
    }

    val departures = remember(nowMinutes, isWeekend, fromCampus, metroIdx) {
        getUpcomingBusDepartures(nowMinutes, isWeekend, fromCampus, metroOptions[metroIdx])
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
    ) {
        TopNavBar(title = "嘉定时刻表", subtitle = "轨交 11 / 14 号线班车实时倒计时", onBack = onBack)

        LazyColumn(
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            // 全新防溢出两行分段筛选器
            item {
                TongjiCard(contentPadding = PaddingValues(12.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                        SegmentedControl(
                            options = listOf("学校出发", "返回学校"),
                            selectedIndex = if (fromCampus) 0 else 1,
                            onSelect = { fromCampus = it == 0 },
                            modifier = Modifier.weight(1f)
                        )
                        SegmentedControl(
                            options = listOf("工作日", "双休节假"),
                            selectedIndex = if (isWeekend) 1 else 0,
                            onSelect = { isWeekend = it == 1 },
                            modifier = Modifier.weight(1f)
                        )
                    }
                    Spacer(Modifier.height(8.dp))
                    SegmentedControl(
                        options = metroOptions,
                        selectedIndex = metroIdx,
                        onSelect = { metroIdx = it }
                    )
                }
            }

            items(departures, key = { it.lineId }) { d ->
                TongjiCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                Text(d.lineName, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                                Text(
                                    "${d.metroLine} · ${d.fare}",
                                    fontSize = 10.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = colors.accent,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(6.dp))
                                        .background(colors.accentSoft)
                                        .padding(horizontal = 6.dp, vertical = 1.dp)
                                )
                            }
                            Text("上车点：${d.boardingStop}", fontSize = 12.sp, color = colors.textSecondary)
                            if (d.followingTimes.isNotEmpty()) {
                                Text("后续班次：${d.followingTimes.joinToString(" / ")}", fontSize = 11.5.sp, color = colors.textSecondary)
                            }
                        }
                        Spacer(Modifier.width(10.dp))
                        Column(
                            horizontalAlignment = Alignment.End,
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(if (d.endedToday) colors.innerBg else colors.accentSoft)
                                .padding(horizontal = 10.dp, vertical = 7.dp)
                        ) {
                            Text(
                                text = d.nextTime,
                                fontSize = 17.sp,
                                fontWeight = FontWeight.Bold,
                                color = if (d.endedToday) colors.textSecondary else colors.accent
                            )
                            if (!d.endedToday) {
                                Text("${d.minutesLeft} 分钟后", fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold, color = colors.success)
                            }
                        }
                    }
                }
            }

            item {
                TongjiCard {
                    SectionHeader("完整高清时刻表", "点击放大")
                    listOf(R.drawable.bus_schedule_1, R.drawable.bus_schedule_2, R.drawable.bus_schedule_3).forEach { resId ->
                        Image(
                            painter = painterResource(resId),
                            contentDescription = "嘉定校区时刻表",
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 6.dp)
                                .clip(RoundedCornerShape(12.dp))
                                .border(0.7.dp, colors.border, RoundedCornerShape(12.dp))
                                .clickable { previewImageRes = resId },
                            contentScale = ContentScale.FillWidth
                        )
                    }
                }
            }
        }
    }

    if (previewImageRes != null) {
        Dialog(
            onDismissRequest = { previewImageRes = null },
            properties = DialogProperties(usePlatformDefaultWidth = false)
        ) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(Color.Black.copy(alpha = 0.92f))
                    .clickable { previewImageRes = null },
                contentAlignment = Alignment.Center
            ) {
                Image(
                    painter = painterResource(previewImageRes!!),
                    contentDescription = "高清时刻表大图",
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(12.dp),
                    contentScale = ContentScale.Fit
                )
                IconButton(
                    onClick = { previewImageRes = null },
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .padding(16.dp)
                ) {
                    Icon(Icons.Rounded.Close, contentDescription = "关闭", tint = Color.White)
                }
            }
        }
    }
}

// ===================== 专注自习番茄钟 =====================
@Composable
fun StudyFocusScreen(onBack: () -> Unit) {
    val colors = LocalTongjiColors.current
    val presets = remember { listOf(25, 45, 60) }
    var presetIdx by remember { mutableIntStateOf(0) }
    val totalSec = presets[presetIdx] * 60
    var remainingSec by remember { mutableIntStateOf(totalSec) }
    var running by remember { mutableStateOf(false) }

    LaunchedEffect(running, remainingSec) {
        if (running && remainingSec > 0) {
            delay(1000L)
            remainingSec -= 1
        } else if (remainingSec == 0) {
            running = false
        }
    }

    val progress = (remainingSec.toFloat() / totalSec.toFloat()).coerceIn(0f, 1f)
    val mm = (remainingSec / 60).toString().padStart(2, '0')
    val ss = (remainingSec % 60).toString().padStart(2, '0')

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
    ) {
        TopNavBar(title = "专注自习", subtitle = "图书馆沉浸番茄钟", onBack = onBack)

        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            Box(
                modifier = Modifier.size(240.dp),
                contentAlignment = Alignment.Center
            ) {
                Canvas(modifier = Modifier.fillMaxSize()) {
                    val strokeWidth = 10.dp.toPx()
                    val pad = strokeWidth / 2f
                    val arcSize = Size(size.width - strokeWidth, size.height - strokeWidth)
                    drawArc(
                        color = colors.border,
                        startAngle = 0f,
                        sweepAngle = 360f,
                        useCenter = false,
                        topLeft = Offset(pad, pad),
                        size = arcSize,
                        style = Stroke(width = strokeWidth, cap = StrokeCap.Round)
                    )
                    drawArc(
                        color = colors.accent,
                        startAngle = -90f,
                        sweepAngle = 360f * progress,
                        useCenter = false,
                        topLeft = Offset(pad, pad),
                        size = arcSize,
                        style = Stroke(width = strokeWidth, cap = StrokeCap.Round)
                    )
                }
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("$mm:$ss", fontSize = 48.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                    Spacer(Modifier.height(4.dp))
                    Text(
                        text = if (running) "专注进行中..." else if (remainingSec == 0) "本轮专注已完成！" else "准备就绪",
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Medium,
                        color = colors.accent
                    )
                }
            }

            Spacer(Modifier.height(28.dp))
            SegmentedControl(
                options = presets.map { "${it} 分钟" },
                selectedIndex = presetIdx,
                onSelect = { idx ->
                    running = false
                    presetIdx = idx
                    remainingSec = presets[idx] * 60
                },
                modifier = Modifier.fillMaxWidth(0.84f)
            )

            Spacer(Modifier.height(24.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Button(
                    onClick = { running = !running },
                    shape = RoundedCornerShape(999.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accent),
                    contentPadding = PaddingValues(horizontal = 24.dp, vertical = 12.dp)
                ) {
                    Icon(if (running) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, null, tint = Color.White)
                    Spacer(Modifier.width(6.dp))
                    Text(if (running) "暂停" else "开始专注", color = Color.White, fontWeight = FontWeight.Bold)
                }
                OutlinedButton(
                    onClick = {
                        running = false
                        remainingSec = totalSec
                    },
                    shape = RoundedCornerShape(999.dp),
                    border = BorderStroke(1.dp, colors.border),
                    contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp)
                ) {
                    Icon(Icons.Rounded.Refresh, null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("重置", fontWeight = FontWeight.SemiBold)
                }
            }
        }
    }
}
