package com.tongji.daily.ui.screens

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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AccessTime
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.QrCodeScanner
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.core.TONGJI_BELL_SCHEDULE
import com.tongji.daily.core.periodTimeRange
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.EmptyMascotView
import com.tongji.daily.ui.components.SectionHeader
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.theme.LocalTongjiColors
import java.util.Calendar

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

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HomeScreen(
    vm: AppStateViewModel,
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

    val todayDow = Calendar.getInstance().get(Calendar.DAY_OF_WEEK) - 1 // 0=周日..6=周六
    val tomorrowDow = (todayDow + 1) % 7
    val curWeek = calStatus.currentWeek
    val todayCourses = remember(courses, curWeek, todayDow) {
        if (curWeek <= 0) emptyList()
        else courses.filter { it.dayOfWeek == todayDow && it.weekOfTerm.contains(curWeek) }
            .sortedBy { it.timeSpan.minOrNull() ?: 1 }
    }
    val tomorrowCourses = remember(courses, curWeek, tomorrowDow) {
        if (curWeek <= 0) emptyList()
        else courses.filter { it.dayOfWeek == tomorrowDow && it.weekOfTerm.contains(curWeek) }
            .sortedBy { it.timeSpan.minOrNull() ?: 1 }
    }
    val selectedCanvasCount = canvasAccounts.count { it.selected }
    val pendingTodos = todos.filter { !it.completed }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
        contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 108.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        // 顶部问候 + 校历周次 + 作息表/卡片显示按钮
        item {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "${greetingPrefix()}，${settings.nickname.ifBlank { "同济人" }}",
                        fontSize = 24.sp,
                        fontWeight = FontWeight.Bold,
                        color = colors.textPrimary
                    )
                    Spacer(Modifier.height(4.dp))
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text(
                            text = calStatus.shortLabel,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = colors.accent,
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(colors.accentSoft)
                                .padding(horizontal = 10.dp, vertical = 3.dp)
                        )
                        Text(
                            text = calStatus.semesterName,
                            fontSize = 12.sp,
                            color = colors.textSecondary,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }
                IconButton(
                    onClick = { showBellSheet = true },
                    modifier = Modifier
                        .size(40.dp)
                        .clip(CircleShape)
                        .background(colors.cardBg)
                        .border(0.7.dp, colors.border, CircleShape)
                ) {
                    Icon(Icons.Rounded.AccessTime, contentDescription = "作息表", tint = colors.accent)
                }
                Spacer(Modifier.width(8.dp))
                IconButton(
                    onClick = { showCardsSheet = true },
                    modifier = Modifier
                        .size(40.dp)
                        .clip(CircleShape)
                        .background(colors.cardBg)
                        .border(0.7.dp, colors.border, CircleShape)
                ) {
                    Icon(Icons.Rounded.Tune, contentDescription = "首页卡片设置", tint = colors.textPrimary)
                }
            }
        }

        // 1. Canvas 课堂批量签到快捷卡片
        if (settings.showCanvasCard) {
            item {
                TongjiCard(onClick = { onNavigate("canvas_home") }) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = "Canvas 签到",
                            fontSize = 17.sp,
                            fontWeight = FontWeight.Bold,
                            color = colors.textPrimary,
                            modifier = Modifier.weight(1f)
                        )
                        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = colors.textSecondary)
                    }
                    Spacer(Modifier.height(6.dp))
                    Text(
                        text = if (canvasAccounts.isEmpty()) "尚未添加账号，点击添加或剪贴板导入 BatchTJ 账号"
                        else "已选 $selectedCanvasCount / 共 ${canvasAccounts.size} 个账号",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = colors.textPrimary
                    )
                    Text(
                        text = "无状态独立会话并发签到，点击「直接扫码」一键完成课堂点名",
                        fontSize = 12.sp,
                        color = colors.textSecondary,
                        modifier = Modifier.padding(top = 2.dp, bottom = 12.dp)
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedButton(
                            onClick = { onNavigate("canvas_home") },
                            modifier = Modifier.weight(1f),
                            shape = RoundedCornerShape(999.dp)
                        ) {
                            Text("账号与分组", color = colors.accent, fontWeight = FontWeight.Medium)
                        }
                        Button(
                            onClick = { onNavigate("canvas_scan") },
                            modifier = Modifier.weight(1f),
                            shape = RoundedCornerShape(999.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = colors.accent)
                        ) {
                            Icon(Icons.Rounded.QrCodeScanner, null, modifier = Modifier.size(16.dp), tint = Color.White)
                            Spacer(Modifier.width(4.dp))
                            Text("直接扫码 ($selectedCanvasCount)", color = Color.White, fontWeight = FontWeight.Medium)
                        }
                    }
                }
            }
        }

        // 2. 今明课程卡片
        if (settings.showScheduleCard) {
            item {
                TongjiCard(onClick = { onNavigate("schedule") }) {
                    SectionHeader(
                        title = "本地课表",
                        badge = calStatus.shortLabel
                    ) {
                        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = colors.textSecondary)
                    }
                    if (todayCourses.isEmpty() && tomorrowCourses.isEmpty()) {
                        EmptyMascotView(
                            if (curWeek <= 0) "假期愉快~ 好好休息，迎接新学期！"
                            else "今明两日没有课程哦~ 去享受草莓蛋糕吧！"
                        )
                    } else {
                        if (todayCourses.isNotEmpty()) {
                            Text("今日课程", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = colors.accent)
                            Spacer(Modifier.height(6.dp))
                            todayCourses.forEach { c ->
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(vertical = 4.dp)
                                        .clip(RoundedCornerShape(12.dp))
                                        .background(colors.innerBg)
                                        .padding(horizontal = 12.dp, vertical = 10.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(c.name, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                                        Text(
                                            "${periodTimeRange(c.timeSpan)} · ${c.location.ifBlank { "地点待定" }}",
                                            fontSize = 12.sp,
                                            color = colors.textSecondary
                                        )
                                    }
                                    Text(
                                        "第${c.timeSpan.minOrNull()}-${c.timeSpan.maxOrNull()}节",
                                        fontSize = 11.sp,
                                        color = colors.accent,
                                        fontWeight = FontWeight.Medium
                                    )
                                }
                            }
                        }
                        if (tomorrowCourses.isNotEmpty()) {
                            Spacer(Modifier.height(6.dp))
                            Text("明日课程 (${tomorrowCourses.size} 节)", fontSize = 12.sp, color = colors.textSecondary)
                        }
                    }
                }
            }
        }

        // 3. 考试信息卡片
        if (settings.showExamCard) {
            item {
                TongjiCard(onClick = { onNavigate("exams") }) {
                    SectionHeader(title = "考试信息", badge = if (exams.isNotEmpty()) "${exams.size} 场" else "") {
                        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = colors.textSecondary)
                    }
                    if (exams.isEmpty()) {
                        EmptyMascotView("锵锵 最近——没·考·试！")
                    } else {
                        exams.take(3).forEachIndexed { i, exam ->
                            if (i > 0) HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 6.dp))
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(exam.subject, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                                    Text(
                                        "${exam.startTimeText} · ${exam.location.ifBlank { "考场待定" }}",
                                        fontSize = 12.sp,
                                        color = colors.textSecondary
                                    )
                                }
                                Text(
                                    exam.type,
                                    fontSize = 11.sp,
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
                    SectionHeader(title = "待办事项", badge = if (pendingTodos.isNotEmpty()) "${pendingTodos.size} 项未完成" else "") {
                        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = colors.textSecondary)
                    }
                    if (pendingTodos.isEmpty()) {
                        EmptyMascotView("今日无事一身轻~")
                    } else {
                        pendingTodos.take(4).forEach { todo ->
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clickable { vm.toggleTodo(todo.id) }
                                    .padding(vertical = 6.dp),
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
                                    Text(todo.title, fontSize = 14.sp, fontWeight = FontWeight.Medium, color = colors.textPrimary)
                                    if (todo.dueText.isNotBlank()) {
                                        Text("截止：${todo.dueText} · ${todo.channel}", fontSize = 11.sp, color = colors.textSecondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // 同济现行 11 节次作息时间表弹窗
    if (showBellSheet) {
        ModalBottomSheet(onDismissRequest = { showBellSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 8.dp)
            ) {
                Text("同济大学 11 节次作息时间表", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                Text(calStatus.detailLabel, fontSize = 12.sp, color = colors.textSecondary, modifier = Modifier.padding(top = 4.dp, bottom = 12.dp))
                TONGJI_BELL_SCHEDULE.forEach { slot ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 5.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            "${slot.section} 第 ${slot.period} 节",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Medium,
                            color = colors.textPrimary,
                            modifier = Modifier.weight(1f)
                        )
                        Text("${slot.start} - ${slot.end}", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = colors.accent)
                    }
                }
                Spacer(Modifier.height(24.dp))
            }
        }
    }

    // 首页显示卡片快捷设置弹窗
    if (showCardsSheet) {
        ModalBottomSheet(onDismissRequest = { showCardsSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("首页显示卡片", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                CardToggleRow("Canvas 课堂签到卡片", settings.showCanvasCard) { v -> vm.updateSettings { it.copy(showCanvasCard = v) } }
                CardToggleRow("今明两日课程", settings.showScheduleCard) { v -> vm.updateSettings { it.copy(showScheduleCard = v) } }
                CardToggleRow("考试信息倒计时", settings.showExamCard) { v -> vm.updateSettings { it.copy(showExamCard = v) } }
                CardToggleRow("待办与 Canvas 作业", settings.showTodoCard) { v -> vm.updateSettings { it.copy(showTodoCard = v) } }
                Spacer(Modifier.height(24.dp))
            }
        }
    }
}

@Composable
private fun CardToggleRow(label: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    val colors = LocalTongjiColors.current
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(label, fontSize = 15.sp, color = colors.textPrimary, modifier = Modifier.weight(1f))
        Switch(checked = checked, onCheckedChange = onChange)
    }
}
