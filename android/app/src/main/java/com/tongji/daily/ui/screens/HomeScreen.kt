package com.tongji.daily.ui.screens

import android.graphics.Color as AndroidColor
import androidx.compose.foundation.BorderStroke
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
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AccessTime
import androidx.compose.material.icons.rounded.Calculate
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.DirectionsBus
import androidx.compose.material.icons.rounded.QrCodeScanner
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.Timer
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.core.CourseItem
import com.tongji.daily.core.TONGJI_BELL_SCHEDULE
import com.tongji.daily.core.extractCourseRgb
import com.tongji.daily.core.periodTimeRange
import com.tongji.daily.core.resolveTongjiCalendarWeek
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.EmptyMascotView
import com.tongji.daily.ui.components.GlassActionPill
import com.tongji.daily.ui.components.GlassVariant
import com.tongji.daily.ui.components.LiquidGlassCard
import com.tongji.daily.ui.components.SectionHeader
import com.tongji.daily.ui.components.SheetHeaderBar
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.components.UserAvatarImage
import com.tongji.daily.ui.components.mainTabContentPadding
import com.tongji.daily.ui.theme.LocalTongjiColors
import java.util.Calendar

private val WEEKDAY_CN = arrayOf("周日", "周一", "周二", "周三", "周四", "周五", "周六")

private fun greetingPrefix(): String {
    val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
    return when (hour) {
        in 5..10 -> "早上好"
        in 11..13 -> "中午好"
        in 14..17 -> "下午好"
        in 18..22 -> "晚上好"
        else -> "夜深了"
    }
}

private fun parseAccentColor(hex: String): Color {
    val rgb = extractCourseRgb(hex)
    val c = runCatching { AndroidColor.parseColor(rgb) }.getOrDefault(0xFF0B4EA2.toInt())
    return Color(c)
}

private fun hhmmToMinutes(hhmm: String): Int {
    val parts = hhmm.split(":")
    val h = parts.getOrNull(0)?.toIntOrNull() ?: 0
    val m = parts.getOrNull(1)?.toIntOrNull() ?: 0
    return h * 60 + m
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HomeScreen(
    vm: AppStateViewModel,
    listState: LazyListState = rememberLazyListState(),
    onNavigate: (String) -> Unit
) {
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    val calStatus by vm.calendarStatus.collectAsState()
    val courses by vm.courses.collectAsState()
    val exams by vm.exams.collectAsState()
    val todos by vm.todos.collectAsState()
    val canvasAccounts by vm.canvasAccounts.collectAsState()

    var showBellSheet by remember { mutableStateOf(false) }
    var showCardsSheet by remember { mutableStateOf(false) }

    val nowCal = remember { Calendar.getInstance() }
    val tomorrowCal = remember {
        Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, 1) }
    }
    val todayDow = nowCal.get(Calendar.DAY_OF_WEEK) - 1
    val tomorrowDow = tomorrowCal.get(Calendar.DAY_OF_WEEK) - 1
    val todayDateText = "${nowCal.get(Calendar.MONTH) + 1}月${nowCal.get(Calendar.DAY_OF_MONTH)}日 ${WEEKDAY_CN[todayDow]}"
    val tomorrowDateText = "${tomorrowCal.get(Calendar.MONTH) + 1}月${tomorrowCal.get(Calendar.DAY_OF_MONTH)}日 ${WEEKDAY_CN[tomorrowDow]}"
    val nowMinutes = nowCal.get(Calendar.HOUR_OF_DAY) * 60 + nowCal.get(Calendar.MINUTE)

    val tomorrowCalStatus = remember(tomorrowCal.timeInMillis) {
        resolveTongjiCalendarWeek(tomorrowCal.timeInMillis)
    }
    val todayWeek = calStatus.currentWeek
    val tomorrowWeek = tomorrowCalStatus.currentWeek

    val todayCourses = remember(courses, todayWeek, todayDow) {
        if (todayWeek <= 0) emptyList()
        else courses.filter { it.dayOfWeek == todayDow && it.weekOfTerm.contains(todayWeek) }
            .sortedBy { it.timeSpan.minOrNull() ?: 1 }
    }
    val tomorrowCourses = remember(courses, tomorrowWeek, tomorrowDow) {
        if (tomorrowWeek <= 0) emptyList()
        else courses.filter { it.dayOfWeek == tomorrowDow && it.weekOfTerm.contains(tomorrowWeek) }
            .sortedBy { it.timeSpan.minOrNull() ?: 1 }
    }
    val selectedCanvasCount = canvasAccounts.count { it.selected }
    val pendingTodos = todos.filter { !it.completed }

    LazyColumn(
        state = listState,
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
        contentPadding = mainTabContentPadding(top = 14.dp, horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        // 顶部头像 + 问候 + 校历周次 + 作息 / 卡片胶囊按钮（1:1 对齐鸿蒙 V2.0.4）
        item {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                UserAvatarImage(
                    avatarUri = settings.avatarUri,
                    size = 44.dp
                )
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "${greetingPrefix()}，${settings.nickname.ifBlank { "同济人" }}",
                        fontSize = 21.sp,
                        lineHeight = 26.sp,
                        fontWeight = FontWeight.Bold,
                        color = colors.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Spacer(Modifier.height(5.dp))
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text(
                            text = calStatus.shortLabel,
                            fontSize = 11.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = colors.accent,
                            maxLines = 1,
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(colors.accentSoft)
                                .padding(horizontal = 9.dp, vertical = 3.dp)
                        )
                        Text(
                            text = todayDateText,
                            fontSize = 12.sp,
                            color = colors.textSecondary,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                    GlassActionPill(
                        label = "作息",
                        tint = colors.accent,
                        height = 34.dp,
                        onClick = { showBellSheet = true }
                    )
                    GlassActionPill(
                        label = "卡片",
                        tint = colors.textPrimary,
                        height = 34.dp,
                        onClick = { showCardsSheet = true }
                    )
                }
            }
        }

        // 首页快捷入口条（对齐鸿蒙 homeQuickHub）
        item {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                QuickHubChip(Icons.Rounded.CalendarMonth, "本地课表", Modifier.weight(1f)) { onNavigate("schedule") }
                QuickHubChip(Icons.Rounded.Calculate, "绩点测算", Modifier.weight(1f)) { onNavigate("gpa") }
                QuickHubChip(Icons.Rounded.DirectionsBus, "嘉定班车", Modifier.weight(1f)) { onNavigate("bus") }
                QuickHubChip(Icons.Rounded.Timer, "专注自习", Modifier.weight(1f)) { onNavigate("focus") }
            }
        }

        // 1. Canvas 课堂批量签到快捷卡片
        if (settings.showCanvasCard) {
            item {
                TongjiCard(onClick = { onNavigate("canvas_home") }) {
                    SectionHeader(
                        title = "Canvas 签到",
                        badge = if (canvasAccounts.isEmpty()) "待配置" else "$selectedCanvasCount/${canvasAccounts.size} 已选"
                    ) {
                        Icon(
                            Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                            contentDescription = null,
                            tint = colors.textSecondary,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                    Text(
                        text = if (canvasAccounts.isEmpty()) {
                            "尚未添加签到账号，支持一键粘贴导入 BatchTJ JSON"
                        } else {
                            "无状态独立会话并发防串号，点击「直接扫码」一键完成点名"
                        },
                        fontSize = 12.5.sp,
                        lineHeight = 18.sp,
                        color = colors.textSecondary,
                        modifier = Modifier.padding(bottom = 12.dp)
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedButton(
                            onClick = { onNavigate("canvas_home") },
                            modifier = Modifier
                                .weight(1f)
                                .height(42.dp),
                            shape = RoundedCornerShape(999.dp),
                            border = BorderStroke(1.dp, colors.accent.copy(alpha = 0.45f)),
                            contentPadding = PaddingValues(horizontal = 10.dp, vertical = 0.dp)
                        ) {
                            Text(
                                text = "账号与分组",
                                color = colors.accent,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.SemiBold,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                        Button(
                            onClick = { onNavigate("canvas_scan") },
                            modifier = Modifier
                                .weight(1f)
                                .height(42.dp),
                            shape = RoundedCornerShape(999.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = colors.accent),
                            contentPadding = PaddingValues(horizontal = 10.dp, vertical = 0.dp)
                        ) {
                            Icon(Icons.Rounded.QrCodeScanner, null, modifier = Modifier.size(16.dp), tint = Color.White)
                            Spacer(Modifier.width(5.dp))
                            Text(
                                text = "直接扫码 ($selectedCanvasCount)",
                                color = Color.White,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.SemiBold,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                    }
                }
            }
        }

        // 2. 今明课程卡片（同时完整呈现今日与明日课程）
        if (settings.showScheduleCard) {
            item {
                TongjiCard(onClick = { onNavigate("schedule") }) {
                    SectionHeader(
                        title = "今明课程",
                        badge = "今 ${todayCourses.size} · 明 ${tomorrowCourses.size}"
                    ) {
                        Icon(
                            Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                            contentDescription = null,
                            tint = colors.textSecondary,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                    if (todayCourses.isEmpty() && tomorrowCourses.isEmpty()) {
                        EmptyMascotView(
                            if (todayWeek <= 0 && tomorrowWeek <= 0) "假期愉快~ 好好休息，迎接新学期！"
                            else "今明两日没有课程哦~ 去享受草莓蛋糕吧！"
                        )
                    } else {
                        // 今日课程区块
                        DaySectionTitle(
                            dotColor = colors.success,
                            label = "今日 · $todayDateText",
                            countText = "${todayCourses.size} 节"
                        )
                        Spacer(Modifier.height(6.dp))
                        if (todayCourses.isEmpty()) {
                            Text(
                                text = "今日无课，好好休息一下吧~",
                                fontSize = 12.5.sp,
                                color = colors.textSecondary,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(colors.innerBg)
                                    .padding(horizontal = 12.dp, vertical = 10.dp)
                            )
                        } else {
                            var foundNext = false
                            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                todayCourses.forEach { c ->
                                    val startP = (c.timeSpan.minOrNull() ?: 1).coerceIn(1, 11)
                                    val endP = (c.timeSpan.maxOrNull() ?: startP).coerceIn(startP, 11)
                                    val startM = hhmmToMinutes(TONGJI_BELL_SCHEDULE[startP - 1].start)
                                    val endM = hhmmToMinutes(TONGJI_BELL_SCHEDULE[endP - 1].end)
                                    val statusLabel = when {
                                        nowMinutes > endM -> "已结束"
                                        nowMinutes in startM..endM -> "上课中"
                                        !foundNext -> {
                                            foundNext = true
                                            "下节"
                                        }
                                        else -> ""
                                    }
                                    HomeCourseRow(course = c, statusLabel = statusLabel)
                                }
                            }
                        }

                        // 明日课程区块
                        Spacer(Modifier.height(12.dp))
                        DaySectionTitle(
                            dotColor = colors.accent,
                            label = "明日 · $tomorrowDateText",
                            countText = "${tomorrowCourses.size} 节"
                        )
                        Spacer(Modifier.height(6.dp))
                        if (tomorrowCourses.isEmpty()) {
                            Text(
                                text = "明日无课，可自由安排时间",
                                fontSize = 12.5.sp,
                                color = colors.textSecondary,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(colors.innerBg)
                                    .padding(horizontal = 12.dp, vertical = 10.dp)
                            )
                        } else {
                            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                tomorrowCourses.forEach { c ->
                                    HomeCourseRow(course = c, statusLabel = "")
                                }
                            }
                        }
                    }
                }
            }
        }

        // 3. 考试信息卡片
        if (settings.showExamCard) {
            item {
                TongjiCard(onClick = { onNavigate("exams") }) {
                    SectionHeader(
                        title = "考试信息",
                        badge = if (exams.isNotEmpty()) "${exams.size} 场" else ""
                    ) {
                        Icon(
                            Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                            contentDescription = null,
                            tint = colors.textSecondary,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                    if (exams.isEmpty()) {
                        EmptyMascotView("锵锵 最近——没·考·试！")
                    } else {
                        exams.take(3).forEachIndexed { i, exam ->
                            if (i > 0) HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 8.dp))
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                    Text(
                                        exam.subject,
                                        fontSize = 14.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = colors.textPrimary,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                    Text(
                                        "${exam.startTimeText} · ${exam.location.ifBlank { "考场待定" }}",
                                        fontSize = 12.sp,
                                        color = colors.textSecondary,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }
                                Spacer(Modifier.width(8.dp))
                                Text(
                                    exam.type,
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = colors.accent,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(colors.accentSoft)
                                        .padding(horizontal = 8.dp, vertical = 3.dp)
                                )
                            }
                        }
                    }
                }
            }
        }

        // 4. 待办事项卡片
        if (settings.showTodoCard) {
            item {
                TongjiCard(onClick = { onNavigate("todos") }) {
                    SectionHeader(
                        title = "待办事项",
                        badge = if (pendingTodos.isNotEmpty()) "${pendingTodos.size} 项未完成" else ""
                    ) {
                        Icon(
                            Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                            contentDescription = null,
                            tint = colors.textSecondary,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                    if (pendingTodos.isEmpty()) {
                        EmptyMascotView("今日无事一身轻~")
                    } else {
                        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            pendingTodos.take(4).forEach { todo ->
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(12.dp))
                                        .background(colors.innerBg)
                                        .clickable { vm.toggleTodo(todo.id) }
                                        .padding(horizontal = 12.dp, vertical = 10.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Icon(
                                        imageVector = if (todo.completed) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked,
                                        contentDescription = null,
                                        tint = if (todo.completed) colors.success else colors.accent,
                                        modifier = Modifier.size(20.dp)
                                    )
                                    Spacer(Modifier.width(10.dp))
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(
                                            todo.title,
                                            fontSize = 14.sp,
                                            fontWeight = FontWeight.Medium,
                                            color = colors.textPrimary,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                        if (todo.dueText.isNotBlank() || todo.courseName.isNotBlank()) {
                                            Text(
                                                listOfNotNull(
                                                    todo.courseName.takeIf { it.isNotBlank() },
                                                    todo.dueText.takeIf { it.isNotBlank() }?.let { "截止 $it" },
                                                    todo.channel
                                                ).joinToString(" · "),
                                                fontSize = 11.5.sp,
                                                color = colors.textSecondary,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis
                                            )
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

    // 同济现行 11 节次作息时间表弹窗（可滚动 + 实时高亮当前/下节课）
    if (showBellSheet) {
        ModalBottomSheet(onDismissRequest = { showBellSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp, vertical = 6.dp)
            ) {
                SheetHeaderBar(title = "同济大学 11 节次作息时间表", onClose = { showBellSheet = false })
                Text(
                    calStatus.detailLabel,
                    fontSize = 12.sp,
                    color = colors.textSecondary,
                    modifier = Modifier.padding(top = 4.dp, bottom = 12.dp)
                )
                var nextHighlighted = false
                TONGJI_BELL_SCHEDULE.forEach { slot ->
                    val sMin = hhmmToMinutes(slot.start)
                    val eMin = hhmmToMinutes(slot.end)
                    val tag = when {
                        nowMinutes in sMin..eMin -> "上课中"
                        !nextHighlighted && nowMinutes < sMin -> {
                            nextHighlighted = true
                            "下一节"
                        }
                        else -> ""
                    }
                    val active = tag.isNotEmpty()
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 3.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(if (active) colors.accentSoft else colors.innerBg)
                            .padding(horizontal = 12.dp, vertical = 9.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            "${slot.section} · 第 ${slot.period} 节",
                            fontSize = 13.5.sp,
                            fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                            color = if (active) colors.accent else colors.textPrimary,
                            modifier = Modifier.weight(1f)
                        )
                        if (tag.isNotEmpty()) {
                            Text(
                                text = tag,
                                fontSize = 10.sp,
                                fontWeight = FontWeight.Bold,
                                color = Color.White,
                                modifier = Modifier
                                    .padding(end = 8.dp)
                                    .clip(RoundedCornerShape(6.dp))
                                    .background(if (tag == "上课中") colors.success else colors.accent)
                                    .padding(horizontal = 6.dp, vertical = 2.dp)
                            )
                        }
                        Text(
                            "${slot.start} - ${slot.end}",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = colors.accent
                        )
                    }
                }
                Spacer(Modifier.height(18.dp))
            }
        }
    }

    // 首页显示卡片快捷设置弹窗
    if (showCardsSheet) {
        ModalBottomSheet(onDismissRequest = { showCardsSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                SheetHeaderBar(title = "首页显示卡片", onClose = { showCardsSheet = false })
                Text("自由定制首页展示的校园信息卡片", fontSize = 12.sp, color = colors.textSecondary, modifier = Modifier.padding(bottom = 6.dp))
                CardToggleRow("Canvas 课堂签到卡片", settings.showCanvasCard) { v -> vm.updateSettings { it.copy(showCanvasCard = v) } }
                CardToggleRow("今明两日课程", settings.showScheduleCard) { v -> vm.updateSettings { it.copy(showScheduleCard = v) } }
                CardToggleRow("考试信息倒计时", settings.showExamCard) { v -> vm.updateSettings { it.copy(showExamCard = v) } }
                CardToggleRow("待办与 Canvas 作业", settings.showTodoCard) { v -> vm.updateSettings { it.copy(showTodoCard = v) } }
                Spacer(Modifier.height(18.dp))
            }
        }
    }
}

@Composable
private fun QuickHubChip(
    icon: ImageVector,
    label: String,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    val colors = LocalTongjiColors.current
    LiquidGlassCard(
        modifier = modifier,
        radius = 18.dp,
        contentPadding = PaddingValues(vertical = 11.dp, horizontal = 4.dp),
        variant = GlassVariant.THIN,
        onClick = onClick
    ) {
        Column(
            modifier = Modifier.fillMaxWidth(),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            Box(
                modifier = Modifier
                    .size(36.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(if (colors.isDark) Color(0xFF20324E) else Color(0xB8E8F1FC)),
                contentAlignment = Alignment.Center
            ) {
                Icon(icon, contentDescription = label, tint = colors.accent, modifier = Modifier.size(19.dp))
            }
            Text(
                text = label,
                fontSize = 11.5.sp,
                fontWeight = FontWeight.SemiBold,
                color = colors.textPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
    }
}

@Composable
private fun DaySectionTitle(dotColor: Color, label: String, countText: String) {
    val colors = LocalTongjiColors.current
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .size(7.dp)
                .clip(CircleShape)
                .background(dotColor)
        )
        Spacer(Modifier.width(6.dp))
        Text(
            text = label,
            fontSize = 12.5.sp,
            fontWeight = FontWeight.Bold,
            color = dotColor,
            modifier = Modifier.weight(1f)
        )
        Text(
            text = countText,
            fontSize = 11.sp,
            fontWeight = FontWeight.Medium,
            color = colors.textSecondary
        )
    }
}

@Composable
private fun HomeCourseRow(course: CourseItem, statusLabel: String) {
    val colors = LocalTongjiColors.current
    val ended = statusLabel == "已结束"
    val barColor = parseAccentColor(course.colorHex)
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(13.dp))
            .background(colors.innerBg)
            .border(0.6.dp, colors.border, RoundedCornerShape(13.dp))
            .padding(horizontal = 11.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .width(3.5.dp)
                .height(32.dp)
                .clip(RoundedCornerShape(2.dp))
                .background(barColor.copy(alpha = if (ended) 0.4f else 1f))
        )
        Spacer(Modifier.width(10.dp))
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(
                    text = course.name,
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (ended) colors.textSecondary else colors.textPrimary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false)
                )
                if (statusLabel.isNotEmpty()) {
                    Text(
                        text = statusLabel,
                        fontSize = 10.sp,
                        fontWeight = FontWeight.Bold,
                        color = if (ended) colors.textSecondary else Color.White,
                        modifier = Modifier
                            .clip(RoundedCornerShape(5.dp))
                            .background(
                                when (statusLabel) {
                                    "上课中" -> colors.success
                                    "下节" -> colors.accent
                                    else -> colors.border
                                }
                            )
                            .padding(horizontal = 5.dp, vertical = 1.dp)
                    )
                }
            }
            Text(
                text = "${periodTimeRange(course.timeSpan)} · ${course.location.ifBlank { "地点待定" }}",
                fontSize = 12.sp,
                color = colors.textSecondary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
        Spacer(Modifier.width(8.dp))
        val sp = course.timeSpan.minOrNull() ?: 1
        val ep = course.timeSpan.maxOrNull() ?: sp
        Text(
            text = if (sp == ep) "第${sp}节" else "${sp}-${ep}节",
            fontSize = 11.sp,
            fontWeight = FontWeight.SemiBold,
            color = if (ended) colors.textSecondary else colors.accent,
            modifier = Modifier
                .clip(RoundedCornerShape(8.dp))
                .background(if (ended) colors.border.copy(alpha = 0.45f) else colors.accentSoft)
                .padding(horizontal = 7.dp, vertical = 3.dp)
        )
    }
}

@Composable
private fun CardToggleRow(label: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    val colors = LocalTongjiColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .background(colors.innerBg)
            .padding(horizontal = 14.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(label, fontSize = 14.5.sp, fontWeight = FontWeight.Medium, color = colors.textPrimary, modifier = Modifier.weight(1f))
        Switch(checked = checked, onCheckedChange = onChange)
    }
}
