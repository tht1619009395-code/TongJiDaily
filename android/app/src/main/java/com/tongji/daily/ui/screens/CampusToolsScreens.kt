package com.tongji.daily.ui.screens

import android.app.Activity
import android.view.WindowManager
import android.widget.Toast
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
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
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Timer
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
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
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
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
import com.tongji.daily.ui.components.GlassActionPill
import com.tongji.daily.ui.components.GlassVariant
import com.tongji.daily.ui.components.ImmersiveAtmosphere
import com.tongji.daily.ui.components.LiquidGlassCard
import com.tongji.daily.ui.components.NavActionButton
import com.tongji.daily.ui.components.SectionHeader
import com.tongji.daily.ui.components.SegmentedControl
import com.tongji.daily.ui.components.SheetHeaderBar
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors
import kotlinx.coroutines.delay
import java.util.Locale

// ===================== 同济 5.0 绩点计算器（1:1 对齐鸿蒙 GpaPage.ets） =====================
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GpaCalculatorScreen(vm: AppStateViewModel, onBack: () -> Unit) {
    val context = LocalContext.current
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    val entries by vm.gpaCourses.collectAsState()
    val summary = remember(entries) { calculateTongjiGpa(entries) }

    var showSheet by remember { mutableStateOf(false) }
    var editingEntry by remember { mutableStateOf<GpaCourseEntry?>(null) }
    var targetGpaInput by remember { mutableStateOf("4.5") }
    var remainCreditsInput by remember { mutableStateOf("20") }

    val neededGpa = remember(summary, targetGpaInput, remainCreditsInput) {
        val target = targetGpaInput.toDoubleOrNull() ?: return@remember null
        val rem = remainCreditsInput.toDoubleOrNull() ?: return@remember null
        requiredFutureGpa(summary.totalCredits, summary.weightedGpa5, rem, target)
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
                .imePadding()
        ) {
            TopNavBar(title = "同济绩点测算", onBack = onBack) {
                NavActionButton(Icons.Rounded.Add, "添加课程", colors.accent) {
                    editingEntry = null
                    showSheet = true
                }
            }

            LazyColumn(
                contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 6.dp, bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                // 顶部同济 5.0 / 4.0 双制英雄液态玻璃卡
                item {
                    LiquidGlassCard(radius = 24.dp, contentPadding = PaddingValues(18.dp), variant = GlassVariant.HERO) {
                        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text("同济 5.0 制加权绩点", fontSize = 12.sp, color = Color(0xD9FFFFFF))
                                Text(
                                    String.format(Locale.US, "%.3f", summary.weightedGpa5),
                                    fontSize = 36.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = Color.White
                                )
                            }
                            Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                Text(
                                    "4.0 换算：${String.format(Locale.US, "%.3f", summary.weightedGpa4)}",
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = Color.White
                                )
                                Text(
                                    "已计学分：${String.format(Locale.US, "%.1f", summary.totalCredits)} · ${entries.size} 门",
                                    fontSize = 11.5.sp,
                                    color = Color(0xE6FFFFFF)
                                )
                            }
                        }

                        Spacer(Modifier.height(10.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            TongjiGradeLevel.entries.forEach { g ->
                                val cnt = entries.count { it.grade == g }
                                Text(
                                    text = "${g.label.take(1)} $cnt",
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.Medium,
                                    color = Color.White,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(999.dp))
                                        .background(Color(0x2EFFFFFF))
                                        .padding(horizontal = 8.dp, vertical = 3.dp)
                                )
                            }
                        }

                        Spacer(Modifier.height(12.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                            GlassActionPill(
                                label = "添加课程",
                                icon = Icons.Rounded.Add,
                                tint = if (colors.isDark) Color.White else colors.accent,
                                bgColor = if (colors.isDark) Color(0xFF2563EB) else Color(0xF5FFFFFF),
                                borderColor = Color.Transparent,
                                height = 36.dp,
                                modifier = Modifier.weight(1f)
                            ) {
                                editingEntry = null
                                showSheet = true
                            }
                            GlassActionPill(
                                label = "从课表导入",
                                icon = Icons.Rounded.CloudDownload,
                                tint = Color.White,
                                bgColor = if (colors.isDark) Color(0x2E60A5FA) else Color(0x36FFFFFF),
                                borderColor = Color(0x45FFFFFF),
                                height = 36.dp,
                                modifier = Modifier.weight(1f)
                            ) {
                                val added = vm.importGpaFromLocalSchedule()
                                Toast.makeText(
                                    context,
                                    if (added > 0) "已从本地课表导入 $added 门课程（点击条目可调整成绩）" else "本地课表为空或课程已全部在列表中",
                                    Toast.LENGTH_SHORT
                                ).show()
                            }
                        }
                    }
                }

                // 目标绩点倒推规划
                item {
                    LiquidGlassCard {
                        SectionHeader("目标绩点倒推规划", "5.0 制")
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.padding(bottom = 10.dp)) {
                            listOf("4.8", "4.5", "4.2", "4.0").forEach { preset ->
                                val active = targetGpaInput == preset
                                Text(
                                    text = "目标 $preset",
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.Medium,
                                    color = if (active) Color.White else colors.accent,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(999.dp))
                                        .background(if (active) colors.accentSolid else colors.accentSoft)
                                        .clickable { targetGpaInput = preset }
                                        .padding(horizontal = 10.dp, vertical = 4.dp)
                                )
                            }
                        }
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
                            neededGpa > 5.0 -> "后续平均需 ${String.format(Locale.US, "%.2f", neededGpa)}（超过满绩 5.0，建议调整目标或增加学分）"
                            neededGpa <= 0.0 -> "当前绩点已达标，继续保持即可！"
                            else -> "后续学分需保持平均绩点 ≥ ${String.format(Locale.US, "%.2f", neededGpa)} / 5.00"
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

                // 课程成绩明细
                item {
                    LiquidGlassCard {
                        SectionHeader("课程成绩明细", "${entries.size} 门 · 点按编辑")
                        if (entries.isEmpty()) {
                            EmptyMascotView("点击上方「添加课程」或「从课表导入」，自动按同济 5.0 规则测算~")
                        } else {
                            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                entries.forEach { e ->
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .clip(RoundedCornerShape(13.dp))
                                            .background(if (colors.isDark) Color(0x401A263C) else Color(0xB8FFFFFF))
                                            .clickable {
                                                editingEntry = e
                                                showSheet = true
                                            }
                                            .padding(horizontal = 12.dp, vertical = 10.dp),
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(e.name, fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                            Text("${e.credits} 学分 · ${e.grade.label}", fontSize = 12.sp, color = colors.textSecondary)
                                        }
                                        Text(
                                            text = String.format(Locale.US, "%.1f", e.grade.gpa5),
                                            fontSize = 14.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = colors.accent,
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(10.dp))
                                                .background(colors.accentSoft)
                                                .padding(horizontal = 10.dp, vertical = 4.dp)
                                        )
                                        Spacer(Modifier.width(8.dp))
                                        GlassActionPill(
                                            icon = Icons.Rounded.Delete,
                                            tint = colors.danger,
                                            bgColor = colors.dangerSoft,
                                            borderColor = Color.Transparent,
                                            height = 30.dp
                                        ) {
                                            vm.deleteGpaCourse(e.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showSheet) {
        val target = editingEntry
        var name by remember(target) { mutableStateOf(target?.name ?: "") }
        var credits by remember(target) { mutableStateOf(target?.credits?.toString() ?: "3.0") }
        var grade by remember(target) { mutableStateOf(target?.grade ?: TongjiGradeLevel.EXCELLENT) }

        ModalBottomSheet(onDismissRequest = { showSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .imePadding()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(11.dp)
            ) {
                SheetHeaderBar(title = if (target != null) "编辑成绩条目" else "添加成绩条目", onClose = { showSheet = false })
                OutlinedTextField(value = name, onValueChange = { name = it }, label = { Text("课程名称*") }, singleLine = true, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth())
                OutlinedTextField(value = credits, onValueChange = { credits = it }, label = { Text("学分（如 4.0）") }, singleLine = true, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth())
                Text("同济五级制成绩", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = colors.textSecondary)
                TongjiGradeLevel.entries.forEach { g ->
                    val active = grade == g
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(if (active) colors.accentSolid else colors.innerBg)
                            .clickable { grade = g }
                            .padding(horizontal = 14.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(g.label, fontSize = 14.sp, fontWeight = if (active) FontWeight.Bold else FontWeight.Medium, color = if (active) Color.White else colors.textPrimary, modifier = Modifier.weight(1f))
                        Text("5.0制 ${g.gpa5} · 4.0制 ${g.gpa4}", fontSize = 12.sp, color = if (active) Color(0xE6FFFFFF) else colors.textSecondary)
                    }
                }
                Button(
                    onClick = {
                        val cr = credits.toDoubleOrNull() ?: 0.0
                        if (name.isBlank() || cr <= 0) {
                            Toast.makeText(context, "请填写课程名称与大于 0 的学分", Toast.LENGTH_SHORT).show()
                            return@Button
                        }
                        vm.upsertGpaCourse(
                            GpaCourseEntry(
                                id = target?.id ?: java.util.UUID.randomUUID().toString(),
                                name = name.trim(),
                                credits = cr,
                                grade = grade
                            )
                        )
                        showSheet = false
                    },
                    modifier = Modifier.fillMaxWidth().height(46.dp),
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid)
                ) {
                    Text(if (target != null) "保存修改" else "加入测算", color = Color.White, fontWeight = FontWeight.Bold)
                }
                Spacer(Modifier.height(14.dp))
            }
        }
    }
}

// ===================== 嘉定校区班车实时倒计时与高清双指缩放时刻表 =====================
@Composable
fun BusScheduleScreen(vm: AppStateViewModel, onBack: () -> Unit) {
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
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
            TopNavBar(title = "嘉定时刻表", subtitle = "轨交 11 / 14 号线班车实时倒计时", onBack = onBack)

            LazyColumn(
                contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 6.dp, bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                item {
                    LiquidGlassCard(radius = 20.dp, contentPadding = PaddingValues(12.dp), variant = GlassVariant.THIN) {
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
                    LiquidGlassCard {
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
                    LiquidGlassCard {
                        SectionHeader("完整高清时刻表", "双指缩放")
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
    }

    // 自研手势双指缩放 / 拖拽 / 双击还原看图器（对齐鸿蒙原图看图器）
    if (previewImageRes != null) {
        var scale by remember(previewImageRes) { mutableFloatStateOf(1f) }
        var offset by remember(previewImageRes) { mutableStateOf(Offset.Zero) }

        Dialog(
            onDismissRequest = { previewImageRes = null },
            properties = DialogProperties(usePlatformDefaultWidth = false)
        ) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(Color.Black.copy(alpha = 0.94f))
                    .pointerInput(Unit) {
                        detectTransformGestures { _, pan, zoom, _ ->
                            val nextScale = (scale * zoom).coerceIn(1f, 4.5f)
                            scale = nextScale
                            offset = if (nextScale <= 1.02f) Offset.Zero else Offset(
                                (offset.x + pan.x).coerceIn(-600f * nextScale, 600f * nextScale),
                                (offset.y + pan.y).coerceIn(-800f * nextScale, 800f * nextScale)
                            )
                        }
                    }
                    .pointerInput(Unit) {
                        detectTapGestures(
                            onDoubleTap = {
                                if (scale > 1.2f) {
                                    scale = 1f
                                    offset = Offset.Zero
                                } else {
                                    scale = 2.4f
                                }
                            }
                        )
                    },
                contentAlignment = Alignment.Center
            ) {
                Image(
                    painter = painterResource(previewImageRes!!),
                    contentDescription = "高清时刻表大图",
                    modifier = Modifier
                        .fillMaxWidth()
                        .graphicsLayer {
                            scaleX = scale
                            scaleY = scale
                            translationX = offset.x
                            translationY = offset.y
                        }
                        .padding(10.dp),
                    contentScale = ContentScale.Fit
                )
                Text(
                    text = "双指缩放 · 双击切换倍率",
                    fontSize = 11.5.sp,
                    color = Color.White.copy(alpha = 0.78f),
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .navigationBarsPadding()
                        .padding(bottom = 24.dp)
                        .clip(RoundedCornerShape(999.dp))
                        .background(Color.White.copy(alpha = 0.14f))
                        .padding(horizontal = 14.dp, vertical = 6.dp)
                )
                IconButton(
                    onClick = { previewImageRes = null },
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .padding(18.dp)
                ) {
                    Icon(Icons.Rounded.Close, contentDescription = "关闭", tint = Color.White)
                }
            }
        }
    }
}

// ===================== 专注自习室（1:1 对齐鸿蒙 FocusPage.ets） =====================
@Composable
fun StudyFocusScreen(vm: AppStateViewModel, onBack: () -> Unit) {
    val context = LocalContext.current
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    val stats by vm.focusStats.collectAsState()

    val presets = remember { listOf(25, 45, 60, 5) }
    var presetIdx by remember { mutableIntStateOf(0) }
    var customMinutes by remember { mutableIntStateOf(25) }
    var totalSec by remember { mutableIntStateOf(25 * 60) }
    var remainingSec by remember { mutableIntStateOf(25 * 60) }
    var running by remember { mutableStateOf(false) }
    var taskLabel by remember { mutableStateOf("") }
    var keepAwake by remember { mutableStateOf(true) }

    // 专注中屏幕常亮
    DisposableEffect(running, keepAwake) {
        val window = (context as? Activity)?.window
        if (running && keepAwake) {
            window?.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window?.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
        onDispose {
            window?.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    LaunchedEffect(running, remainingSec) {
        if (running && remainingSec > 0) {
            delay(1000L)
            remainingSec -= 1
            if (remainingSec == 0) {
                running = false
                val completedMins = (totalSec / 60).coerceAtLeast(1)
                if (presetIdx != 3) {
                    vm.recordFocusSession(completedMins)
                    Toast.makeText(context, "专注 $completedMins 分钟完成，已计入今日自习统计！", Toast.LENGTH_LONG).show()
                } else {
                    Toast.makeText(context, "休息结束，准备开始下一轮专注！", Toast.LENGTH_SHORT).show()
                }
            }
        }
    }

    val progress = if (totalSec > 0) ((totalSec - remainingSec).toFloat() / totalSec.toFloat()).coerceIn(0f, 1f) else 0f
    val mm = (remainingSec / 60).toString().padStart(2, '0')
    val ss = (remainingSec % 60).toString().padStart(2, '0')
    val ringColor = if (presetIdx == 3) colors.success else colors.accent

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
            TopNavBar(title = "专注自习室", onBack = onBack)

            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 16.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                // 今日 & 累计自习统计条
                LiquidGlassCard(radius = 20.dp, contentPadding = PaddingValues(14.dp), variant = GlassVariant.THIN) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Box(
                            modifier = Modifier
                                .size(40.dp)
                                .clip(RoundedCornerShape(12.dp))
                                .background(colors.accentSoft),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(Icons.Rounded.Timer, null, tint = colors.accent, modifier = Modifier.size(22.dp))
                        }
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text(
                                "今日已专注 ${stats.todayMinutes} 分钟（${stats.todaySessions} 轮）",
                                fontSize = 13.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = colors.textPrimary
                            )
                            Text(
                                "历史累计 ${stats.totalMinutes} 分钟 · ${stats.totalSessions} 轮专注",
                                fontSize = 11.5.sp,
                                color = colors.textSecondary
                            )
                        }
                    }
                }

                SegmentedControl(
                    options = listOf("25分 番茄", "45分 课堂", "60分 深度", "5分 短休"),
                    selectedIndex = presetIdx,
                    onSelect = { idx ->
                        running = false
                        presetIdx = idx
                        customMinutes = presets[idx]
                        totalSec = customMinutes * 60
                        remainingSec = totalSec
                    }
                )

                LiquidGlassCard(radius = 26.dp, contentPadding = PaddingValues(horizontal = 16.dp, vertical = 22.dp)) {
                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(16.dp)
                    ) {
                        OutlinedTextField(
                            value = taskLabel,
                            onValueChange = { taskLabel = it },
                            placeholder = { Text("设定本轮专注目标（如 高数刷题 / 论文写作）", fontSize = 12.5.sp) },
                            singleLine = true,
                            shape = RoundedCornerShape(12.dp),
                            modifier = Modifier.fillMaxWidth()
                        )

                        Box(modifier = Modifier.size(224.dp), contentAlignment = Alignment.Center) {
                            Canvas(modifier = Modifier.fillMaxSize()) {
                                val strokeWidth = 13.dp.toPx()
                                val pad = strokeWidth / 2f
                                val arcSize = Size(size.width - strokeWidth, size.height - strokeWidth)
                                drawArc(
                                    color = ringColor.copy(alpha = 0.22f),
                                    startAngle = 0f,
                                    sweepAngle = 360f,
                                    useCenter = false,
                                    topLeft = Offset(pad, pad),
                                    size = arcSize,
                                    style = Stroke(width = strokeWidth, cap = StrokeCap.Round)
                                )
                                drawArc(
                                    color = ringColor,
                                    startAngle = -90f,
                                    sweepAngle = 360f * progress,
                                    useCenter = false,
                                    topLeft = Offset(pad, pad),
                                    size = arcSize,
                                    style = Stroke(width = strokeWidth, cap = StrokeCap.Round)
                                )
                            }
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text("$mm:$ss", fontSize = 44.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                                Spacer(Modifier.height(4.dp))
                                Text(
                                    text = when {
                                        running && taskLabel.isNotBlank() -> "专注：${taskLabel.trim()}"
                                        running && presetIdx == 3 -> "短暂休息中..."
                                        running -> "沉浸自习中..."
                                        remainingSec == 0 -> "本轮已完成"
                                        else -> "$customMinutes 分钟准备就绪"
                                    },
                                    fontSize = 12.5.sp,
                                    color = colors.textSecondary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            GlassActionPill(label = "-5 分", icon = Icons.AutoMirrored.Rounded.KeyboardArrowLeft, height = 32.dp) {
                                if (!running) {
                                    customMinutes = (customMinutes - 5).coerceIn(5, 120)
                                    totalSec = customMinutes * 60
                                    remainingSec = totalSec
                                }
                            }
                            GlassActionPill(label = "+5 分", icon = Icons.AutoMirrored.Rounded.KeyboardArrowRight, height = 32.dp) {
                                if (!running) {
                                    customMinutes = (customMinutes + 5).coerceIn(5, 120)
                                    totalSec = customMinutes * 60
                                    remainingSec = totalSec
                                }
                            }
                            Spacer(Modifier.weight(1f))
                            Text("常亮", fontSize = 12.sp, color = colors.textSecondary)
                            Switch(checked = keepAwake, onCheckedChange = { keepAwake = it })
                        }
                    }
                }

                Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
                    Button(
                        onClick = {
                            if (remainingSec <= 0) remainingSec = totalSec
                            running = !running
                        },
                        shape = RoundedCornerShape(16.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = if (presetIdx == 3) colors.success else colors.accentSolid),
                        modifier = Modifier.weight(1.5f).height(48.dp)
                    ) {
                        Icon(if (running) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, null, tint = Color.White)
                        Spacer(Modifier.width(6.dp))
                        Text(if (running) "暂停专注" else "开始专注", color = Color.White, fontWeight = FontWeight.Bold)
                    }
                    GlassActionPill(
                        label = "重置",
                        icon = Icons.Rounded.Refresh,
                        tint = colors.textPrimary,
                        height = 48.dp,
                        modifier = Modifier.weight(1f)
                    ) {
                        running = false
                        remainingSec = totalSec
                    }
                }
            }
        }
    }
}
