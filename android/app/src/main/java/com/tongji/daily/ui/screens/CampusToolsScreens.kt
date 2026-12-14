package com.tongji.daily.ui.screens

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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.FilterChip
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.R
import com.tongji.daily.core.GpaCourseEntry
import com.tongji.daily.core.TongjiGradeLevel
import com.tongji.daily.core.calculateTongjiGpa
import com.tongji.daily.core.currentNowMinutesAndWeekend
import com.tongji.daily.core.getUpcomingBusDepartures
import com.tongji.daily.core.requiredFutureGpa
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.SectionHeader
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
    ) {
        TopNavBar(title = "同济绩点计算器", subtitle = "官方 5.0 五分制 · 含目标 GPA 反推", onBack = onBack) {
            IconButton(
                onClick = { showAdd = true },
                modifier = Modifier.size(36.dp).clip(CircleShape).background(colors.cardBg)
            ) {
                Icon(Icons.Rounded.Add, contentDescription = "添加课程", tint = colors.accent)
            }
        }

        LazyColumn(
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                TongjiCard {
                    Row(horizontalArrangement = Arrangement.SpaceEvenly, modifier = Modifier.fillMaxWidth()) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text("同济 5.0 均绩", fontSize = 12.sp, color = colors.textSecondary)
                            Text(
                                String.format(Locale.US, "%.3f", summary.weightedGpa5),
                                fontSize = 28.sp,
                                fontWeight = FontWeight.Bold,
                                color = colors.accent
                            )
                        }
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text("标准 4.0 换算", fontSize = 12.sp, color = colors.textSecondary)
                            Text(
                                String.format(Locale.US, "%.2f", summary.weightedGpa4),
                                fontSize = 22.sp,
                                fontWeight = FontWeight.Bold,
                                color = colors.textPrimary
                            )
                        }
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text("已计学分", fontSize = 12.sp, color = colors.textSecondary)
                            Text(
                                String.format(Locale.US, "%.1f", summary.totalCredits),
                                fontSize = 22.sp,
                                fontWeight = FontWeight.Bold,
                                color = colors.textPrimary
                            )
                        }
                    }
                }
            }

            item {
                TongjiCard {
                    SectionHeader("目标 GPA 反推规划")
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        OutlinedTextField(
                            value = targetGpaInput,
                            onValueChange = { targetGpaInput = it },
                            label = { Text("目标总绩点 (5.0)") },
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                        OutlinedTextField(
                            value = remainCreditsInput,
                            onValueChange = { remainCreditsInput = it },
                            label = { Text("后续学分") },
                            singleLine = true,
                            modifier = Modifier.weight(1f)
                        )
                    }
                    Spacer(Modifier.height(8.dp))
                    val tip = when {
                        neededGpa == null -> "请输入有效数值"
                        neededGpa > 5.0 -> "需要后续均绩 ${String.format(Locale.US, "%.2f", neededGpa)}（超过满绩 5.0，建议调整目标或增加学分）"
                        neededGpa <= 0.0 -> "当前绩点已达标，保持即可！"
                        else -> "后续学分需保持平均绩点 ≥ ${String.format(Locale.US, "%.2f", neededGpa)} / 5.0"
                    }
                    Text(tip, fontSize = 13.sp, fontWeight = FontWeight.Medium, color = colors.accent)
                }
            }

            items(entries, key = { it.id }) { e ->
                TongjiCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(e.name, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                            Text("${e.credits} 学分 · ${e.grade.label}", fontSize = 12.sp, color = colors.textSecondary)
                        }
                        Text(String.format(Locale.US, "%.1f", e.grade.gpa5), fontSize = 18.sp, fontWeight = FontWeight.Bold, color = colors.accent)
                        IconButton(onClick = { vm.deleteGpaCourse(e.id) }) {
                            Icon(Icons.Rounded.Delete, null, tint = colors.danger, modifier = Modifier.size(19.dp))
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
            title = { Text("添加课程成绩") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = name, onValueChange = { name = it }, label = { Text("课程名*") }, singleLine = true)
                    OutlinedTextField(value = credits, onValueChange = { credits = it }, label = { Text("学分") }, singleLine = true)
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        TongjiGradeLevel.entries.forEach { g ->
                            FilterChip(
                                selected = grade == g,
                                onClick = { grade = g },
                                label = { Text("${g.label} · ${g.gpa5} 绩点", fontSize = 12.sp) }
                            )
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
                }) { Text("添加") }
            },
            dismissButton = { TextButton(onClick = { showAdd = false }) { Text("取消") } }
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
    var metroFilter by remember { mutableStateOf("全部") }
    var nowMinutes by remember { mutableIntStateOf(initial.first) }

    LaunchedEffect(Unit) {
        while (true) {
            delay(30_000L)
            nowMinutes = currentNowMinutesAndWeekend().first
        }
    }

    val departures = remember(nowMinutes, isWeekend, fromCampus, metroFilter) {
        getUpcomingBusDepartures(nowMinutes, isWeekend, fromCampus, metroFilter)
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
    ) {
        TopNavBar(title = "时刻表", subtitle = "嘉定校区轨交 11 / 14 号线班车实时倒计时", onBack = onBack)

        LazyColumn(
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    FilterChip(selected = fromCampus, onClick = { fromCampus = true }, label = { Text("学校出发") })
                    FilterChip(selected = !fromCampus, onClick = { fromCampus = false }, label = { Text("返回学校") })
                    FilterChip(selected = !isWeekend, onClick = { isWeekend = false }, label = { Text("工作日") })
                    FilterChip(selected = isWeekend, onClick = { isWeekend = true }, label = { Text("双休节假") })
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf("全部", "11号线", "14号线").forEach { m ->
                        FilterChip(selected = metroFilter == m, onClick = { metroFilter = m }, label = { Text(m) })
                    }
                }
            }

            items(departures, key = { it.lineId }) { d ->
                TongjiCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text("${d.lineName} (${d.metroLine} · ${d.fare})", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                            Text("上车点：${d.boardingStop}", fontSize = 12.sp, color = colors.textSecondary)
                            if (d.followingTimes.isNotEmpty()) {
                                Text("后续班次：${d.followingTimes.joinToString(" / ")}", fontSize = 11.sp, color = colors.textSecondary)
                            }
                        }
                        Column(horizontalAlignment = Alignment.End) {
                            Text(
                                text = d.nextTime,
                                fontSize = 18.sp,
                                fontWeight = FontWeight.Bold,
                                color = if (d.endedToday) colors.textSecondary else colors.accent
                            )
                            if (!d.endedToday) {
                                Text("${d.minutesLeft} 分钟后", fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = colors.success)
                            }
                        }
                    }
                }
            }

            item {
                TongjiCard {
                    SectionHeader("完整高清时刻表")
                    listOf(R.drawable.bus_schedule_1, R.drawable.bus_schedule_2, R.drawable.bus_schedule_3).forEach { resId ->
                        Image(
                            painter = painterResource(resId),
                            contentDescription = "嘉定校区时刻表",
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 6.dp)
                                .clip(RoundedCornerShape(12.dp)),
                            contentScale = ContentScale.FillWidth
                        )
                    }
                }
            }
        }
    }
}

// ===================== 专注自习番茄钟 =====================
@Composable
fun StudyFocusScreen(onBack: () -> Unit) {
    val colors = LocalTongjiColors.current
    var presetMins by remember { mutableIntStateOf(25) }
    var remainingSec by remember { mutableIntStateOf(25 * 60) }
    var running by remember { mutableStateOf(false) }

    LaunchedEffect(running, remainingSec) {
        if (running && remainingSec > 0) {
            delay(1000L)
            remainingSec -= 1
        } else if (remainingSec == 0) {
            running = false
        }
    }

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
                .padding(20.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            Box(
                modifier = Modifier
                    .size(230.dp)
                    .clip(CircleShape)
                    .background(colors.cardBg)
                    .border(6.dp, colors.accent, CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("$mm:$ss", fontSize = 48.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                    Text(if (running) "专注进行中..." else "准备就绪", fontSize = 13.sp, color = colors.accent)
                }
            }

            Spacer(Modifier.height(24.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                listOf(25, 45, 60).forEach { m ->
                    FilterChip(
                        selected = presetMins == m,
                        onClick = {
                            running = false
                            presetMins = m
                            remainingSec = m * 60
                        },
                        label = { Text("${m} 分钟") }
                    )
                }
            }

            Spacer(Modifier.height(24.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Button(
                    onClick = { running = !running },
                    shape = RoundedCornerShape(999.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accent)
                ) {
                    Icon(if (running) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, null, tint = Color.White)
                    Spacer(Modifier.width(6.dp))
                    Text(if (running) "暂停" else "开始专注", color = Color.White)
                }
                OutlinedButton(
                    onClick = {
                        running = false
                        remainingSec = presetMins * 60
                    },
                    shape = RoundedCornerShape(999.dp)
                ) {
                    Icon(Icons.Rounded.Refresh, null)
                    Spacer(Modifier.width(4.dp))
                    Text("重置")
                }
            }
        }
    }
}
