package com.tongji.daily.ui.screens

import android.Manifest
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AccessTime
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.Timer
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.core.ExamItem
import com.tongji.daily.core.TodoItem
import com.tongji.daily.core.parseExamRangeMillis
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.EmptyMascotView
import com.tongji.daily.ui.components.GlassActionPill
import com.tongji.daily.ui.components.GlassVariant
import com.tongji.daily.ui.components.ImmersiveAtmosphere
import com.tongji.daily.ui.components.LiquidGlassCard
import com.tongji.daily.ui.components.NavActionButton
import com.tongji.daily.ui.components.SegmentedControl
import com.tongji.daily.ui.components.SheetHeaderBar
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

private const val EXAM_DAY_MS = 24L * 60L * 60L * 1000L

private fun examCountdownText(timeText: String): Triple<String, Boolean, Boolean> {
    val range = parseExamRangeMillis(timeText) ?: return Triple("待定", false, false)
    val now = System.currentTimeMillis()
    if (now > range.second) return Triple("已结束", false, true)
    if (now >= range.first) return Triple("进行中", true, false)
    val diff = range.first - now
    val days = diff / EXAM_DAY_MS
    val hours = (diff % EXAM_DAY_MS) / 3_600_000L
    val mins = (diff % 3_600_000L) / 60_000L
    val label = when {
        days > 0 -> "剩 ${days}天${hours}时"
        hours > 0 -> "剩 ${hours}时${mins}分"
        else -> "剩 ${mins} 分钟"
    }
    return Triple(label, diff < 3 * EXAM_DAY_MS, false)
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ExamScreen(
    vm: AppStateViewModel,
    onBack: () -> Unit,
    onOpenImportWeb: () -> Unit
) {
    val context = LocalContext.current
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    val exams by vm.exams.collectAsState()

    var filterIdx by remember { mutableIntStateOf(0) } // 0=待考, 1=全部, 2=已结束
    var showSheet by remember { mutableStateOf(false) }
    var editingExam by remember { mutableStateOf<ExamItem?>(null) }

    val calendarPermLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions()
    ) { perms ->
        if (perms[Manifest.permission.WRITE_CALENDAR] == true) {
            val n = vm.syncExamsToSystemCalendar()
            Toast.makeText(context, if (n >= 0) "已写入 $n 条考试提醒到系统日历" else "未找到系统日历账户", Toast.LENGTH_SHORT).show()
        } else {
            Toast.makeText(context, "请先授予日历读写权限", Toast.LENGTH_SHORT).show()
        }
    }

    val upcoming = remember(exams) {
        val now = System.currentTimeMillis()
        exams.filter { (parseExamRangeMillis(it.startTimeText)?.second ?: Long.MAX_VALUE) >= now }
            .sortedBy { parseExamRangeMillis(it.startTimeText)?.first ?: Long.MAX_VALUE }
    }
    val finished = remember(exams, upcoming) {
        val upIds = upcoming.map { it.id }.toSet()
        exams.filterNot { it.id in upIds }
    }
    val displayed = when (filterIdx) {
        0 -> upcoming
        2 -> finished
        else -> exams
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
            TopNavBar(title = "考试倒计时", onBack = onBack) {
                NavActionButton(Icons.Rounded.Add, "添加考试", colors.accent) {
                    editingExam = null
                    showSheet = true
                }
            }

            LazyColumn(
                contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 6.dp, bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                // 1:1 复刻鸿蒙顶部考试总览英雄液态玻璃卡
                item {
                    val nextExam = upcoming.firstOrNull()
                    LiquidGlassCard(radius = 22.dp, contentPadding = PaddingValues(16.dp), variant = GlassVariant.HERO) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Box(
                                modifier = Modifier
                                    .size(44.dp)
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(colors.cardBg),
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(Icons.Rounded.Timer, null, tint = colors.accent, modifier = Modifier.size(24.dp))
                            }
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Text(
                                    text = if (nextExam != null) "下一场：${nextExam.subject}" else "近期暂无待考科目",
                                    fontSize = 16.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = Color.White,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                    text = if (nextExam != null) {
                                        "${examCountdownText(nextExam.startTimeText).first} · ${nextExam.location.ifBlank { "考场待定" }}"
                                    } else {
                                        "可从同济 1 系统在线导入，或点击下方手动添加"
                                    },
                                    fontSize = 12.sp,
                                    color = Color(0xE6FFFFFF),
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }
                        Spacer(Modifier.height(12.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(7.dp), modifier = Modifier.fillMaxWidth()) {
                            GlassActionPill(
                                label = "添加考试",
                                icon = Icons.Rounded.Add,
                                tint = if (colors.isDark) Color.White else colors.accent,
                                bgColor = if (colors.isDark) Color(0xFF2563EB) else Color(0xF5FFFFFF),
                                borderColor = Color.Transparent,
                                height = 35.dp,
                                modifier = Modifier.weight(1f)
                            ) {
                                editingExam = null
                                showSheet = true
                            }
                            GlassActionPill(
                                label = "1系统导入",
                                icon = Icons.Rounded.CloudDownload,
                                tint = Color.White,
                                bgColor = if (colors.isDark) Color(0x2E60A5FA) else Color(0x36FFFFFF),
                                borderColor = Color(0x45FFFFFF),
                                height = 35.dp,
                                modifier = Modifier.weight(1f)
                            ) {
                                onOpenImportWeb()
                            }
                            GlassActionPill(
                                label = "写入日历",
                                icon = Icons.Rounded.CalendarMonth,
                                tint = Color.White,
                                bgColor = if (colors.isDark) Color(0x2E60A5FA) else Color(0x36FFFFFF),
                                borderColor = Color(0x45FFFFFF),
                                height = 35.dp,
                                modifier = Modifier.weight(1f)
                            ) {
                                calendarPermLauncher.launch(arrayOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR))
                            }
                        }
                    }
                }

                // 3 段筛选 + 清空按钮
                item {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        SegmentedControl(
                            options = listOf("待考 (${upcoming.size})", "全部 (${exams.size})", "已结束 (${finished.size})"),
                            selectedIndex = filterIdx,
                            onSelect = { filterIdx = it },
                            modifier = Modifier.weight(1f)
                        )
                        if (exams.isNotEmpty()) {
                            GlassActionPill(
                                icon = Icons.Rounded.Delete,
                                tint = colors.danger,
                                bgColor = colors.dangerSoft,
                                borderColor = Color.Transparent,
                                height = 36.dp
                            ) {
                                vm.clearExams()
                                Toast.makeText(context, "已清空全部考试记录", Toast.LENGTH_SHORT).show()
                            }
                        }
                    }
                }

                if (displayed.isEmpty()) {
                    item {
                        LiquidGlassCard {
                            EmptyMascotView(if (filterIdx == 2) "还没有已结束的考试记录~" else "锵锵 最近——没·考·试！")
                        }
                    }
                } else {
                    items(displayed, key = { it.id }) { exam ->
                        val (cdLabel, urgent, _) = examCountdownText(exam.startTimeText)
                        LiquidGlassCard(
                            radius = 18.dp,
                            contentPadding = PaddingValues(14.dp),
                            onClick = {
                                editingExam = exam
                                showSheet = true
                            }
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                Box(
                                    modifier = Modifier
                                        .width(4.dp)
                                        .height(48.dp)
                                        .clip(RoundedCornerShape(2.dp))
                                        .background(if (urgent) colors.danger else colors.accent)
                                )
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                        Text(
                                            exam.subject,
                                            fontSize = 15.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = colors.textPrimary,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                            modifier = Modifier.weight(1f, fill = false)
                                        )
                                        Text(
                                            exam.type,
                                            fontSize = 10.5.sp,
                                            color = colors.textSecondary,
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(6.dp))
                                                .background(colors.innerBg)
                                                .padding(horizontal = 6.dp, vertical = 2.dp)
                                        )
                                    }
                                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                                        Icon(Icons.Rounded.AccessTime, null, tint = colors.textSecondary, modifier = Modifier.size(13.dp))
                                        Text(exam.startTimeText, fontSize = 12.sp, color = colors.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    }
                                    if (exam.location.isNotBlank()) {
                                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                                            Icon(Icons.Rounded.LocationOn, null, tint = colors.accent, modifier = Modifier.size(13.dp))
                                            Text(exam.location, fontSize = 11.5.sp, color = colors.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                        }
                                    }
                                }
                                Text(
                                    text = cdLabel,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = if (urgent) colors.danger else colors.accent,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(if (urgent) colors.dangerSoft else colors.accentSoft)
                                        .padding(horizontal = 9.dp, vertical = 5.dp)
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    if (showSheet) {
        val target = editingExam
        val defaultDate = remember {
            SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(Date(System.currentTimeMillis() + 7 * EXAM_DAY_MS)) + " 09:00~11:00"
        }
        var subject by remember(target) { mutableStateOf(target?.subject ?: "") }
        var location by remember(target) { mutableStateOf(target?.location ?: "") }
        var timeText by remember(target) { mutableStateOf(target?.startTimeText ?: defaultDate) }
        var examType by remember(target) { mutableStateOf(target?.type ?: "期末考试") }

        ModalBottomSheet(onDismissRequest = { showSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .imePadding()
                    .padding(horizontal = 20.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(11.dp)
            ) {
                SheetHeaderBar(
                    title = if (target == null) "新增考试" else "编辑考试",
                    actionLabel = if (target != null) "删除" else "",
                    actionDanger = true,
                    onAction = target?.let { t ->
                        {
                            vm.deleteExam(t.id)
                            showSheet = false
                            Toast.makeText(context, "已删除考试", Toast.LENGTH_SHORT).show()
                        }
                    },
                    onClose = { showSheet = false }
                )
                OutlinedTextField(value = subject, onValueChange = { subject = it }, label = { Text("考试科目名称（必填）") }, singleLine = true, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth())
                OutlinedTextField(value = location, onValueChange = { location = it }, label = { Text("考场与座位号（如 博楼 302 座15）") }, singleLine = true, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth())
                OutlinedTextField(value = timeText, onValueChange = { timeText = it }, label = { Text("考试时间（YYYY-MM-DD HH:mm~HH:mm）") }, singleLine = true, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth())
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf("期末考试", "期中考试", "随堂测验", "四六级").forEach { tp ->
                        val active = examType == tp
                        Text(
                            text = tp,
                            fontSize = 12.sp,
                            fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                            color = if (active) Color.White else colors.textPrimary,
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(if (active) colors.accentSolid else colors.innerBg)
                                .clickable { examType = tp }
                                .padding(horizontal = 11.dp, vertical = 6.dp)
                        )
                    }
                }
                Button(
                    onClick = {
                        if (subject.isBlank()) {
                            Toast.makeText(context, "请填写考试科目", Toast.LENGTH_SHORT).show()
                            return@Button
                        }
                        vm.upsertExam(
                            ExamItem(
                                id = target?.id ?: java.util.UUID.randomUUID().toString(),
                                subject = subject.trim(),
                                type = examType,
                                location = location.trim(),
                                startTimeText = timeText.trim()
                            )
                        )
                        showSheet = false
                        Toast.makeText(context, "已保存考试安排", Toast.LENGTH_SHORT).show()
                    },
                    modifier = Modifier.fillMaxWidth().height(46.dp),
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid)
                ) {
                    Text("保存考试", color = Color.White, fontWeight = FontWeight.Bold)
                }
                Spacer(Modifier.height(14.dp))
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TodoScreen(
    vm: AppStateViewModel,
    onBack: () -> Unit,
    onOpenCanvasWeb: () -> Unit
) {
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    val todos by vm.todos.collectAsState()
    var showSheet by remember { mutableStateOf(false) }
    var editingTodo by remember { mutableStateOf<TodoItem?>(null) }
    var filterTab by remember { mutableIntStateOf(0) } // 0=待完成, 1=全部, 2=已完成

    val filtered = remember(todos, filterTab) {
        when (filterTab) {
            0 -> todos.filter { !it.completed }
            2 -> todos.filter { it.completed }
            else -> todos
        }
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
            TopNavBar(title = "待办与作业", subtitle = "支持优先级管理与 Canvas DDL", onBack = onBack) {
                NavActionButton(Icons.Rounded.CloudDownload, "打开 Canvas", colors.accent, onOpenCanvasWeb)
            }

            Box(modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp)) {
                SegmentedControl(
                    options = listOf(
                        "待完成 (${todos.count { !it.completed }})",
                        "全部 (${todos.size})",
                        "已完成 (${todos.count { it.completed }})"
                    ),
                    selectedIndex = filterTab,
                    onSelect = { filterTab = it }
                )
            }

            if (filtered.isEmpty()) {
                Box(Modifier.fillMaxSize().padding(16.dp), contentAlignment = Alignment.Center) {
                    LiquidGlassCard {
                        EmptyMascotView(
                            when (filterTab) {
                                2 -> "还没有已完成的任务哦~"
                                else -> "今日无事一身轻~\n点击右下角 + 快速添加待办"
                            }
                        )
                    }
                }
            } else {
                LazyColumn(
                    contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 10.dp, bottom = 92.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    items(filtered, key = { it.id }) { item ->
                        val priLabel = when {
                            item.priority >= 5 -> "高优"
                            item.priority <= 1 -> "低优"
                            else -> "普通"
                        }
                        val priColor = when {
                            item.priority >= 5 -> colors.danger
                            item.priority <= 1 -> colors.textSecondary
                            else -> colors.accent
                        }
                        LiquidGlassCard(
                            radius = 18.dp,
                            contentPadding = PaddingValues(horizontal = 10.dp, vertical = 10.dp),
                            onClick = {
                                editingTodo = item
                                showSheet = true
                            }
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                IconButton(onClick = { vm.toggleTodo(item.id) }) {
                                    Icon(
                                        imageVector = if (item.completed) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked,
                                        contentDescription = null,
                                        tint = if (item.completed) colors.success else colors.accent
                                    )
                                }
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                        Text(
                                            text = item.title,
                                            fontSize = 15.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = if (item.completed) colors.textSecondary else colors.textPrimary,
                                            textDecoration = if (item.completed) TextDecoration.LineThrough else TextDecoration.None,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                            modifier = Modifier.weight(1f, fill = false)
                                        )
                                        Text(
                                            text = priLabel,
                                            fontSize = 10.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = priColor,
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(6.dp))
                                                .background(priColor.copy(alpha = 0.14f))
                                                .padding(horizontal = 6.dp, vertical = 1.dp)
                                        )
                                    }
                                    if (item.dueText.isNotBlank() || item.courseName.isNotBlank()) {
                                        Text(
                                            text = listOfNotNull(
                                                item.courseName.takeIf { it.isNotBlank() },
                                                item.dueText.takeIf { it.isNotBlank() }?.let { "截止 $it" },
                                                item.channel
                                            ).joinToString(" · "),
                                            fontSize = 12.sp,
                                            color = colors.textSecondary,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                    }
                                }
                                IconButton(onClick = { vm.deleteTodo(item.id) }) {
                                    Icon(Icons.Rounded.Delete, contentDescription = "删除", tint = colors.danger, modifier = Modifier.size(19.dp))
                                }
                            }
                        }
                    }
                }
            }
        }

        FloatingActionButton(
            onClick = {
                editingTodo = null
                showSheet = true
            },
            containerColor = colors.accentSolid,
            contentColor = Color.White,
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .navigationBarsPadding()
                .padding(20.dp)
        ) {
            Icon(Icons.Rounded.Add, contentDescription = "新建待办")
        }
    }

    if (showSheet) {
        val target = editingTodo
        var title by remember(target) { mutableStateOf(target?.title ?: "") }
        var course by remember(target) { mutableStateOf(target?.courseName ?: "") }
        var due by remember(target) { mutableStateOf(target?.dueText ?: "") }
        var priority by remember(target) { mutableIntStateOf(target?.priority ?: 3) }

        ModalBottomSheet(onDismissRequest = { showSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .imePadding()
                    .padding(horizontal = 20.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(11.dp)
            ) {
                SheetHeaderBar(
                    title = if (target == null) "新建待办 / 作业" else "编辑待办",
                    actionLabel = if (target != null) "删除" else "",
                    actionDanger = true,
                    onAction = target?.let { t ->
                        {
                            vm.deleteTodo(t.id)
                            showSheet = false
                        }
                    },
                    onClose = { showSheet = false }
                )
                OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("任务标题*") }, singleLine = true, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth())
                OutlinedTextField(value = course, onValueChange = { course = it }, label = { Text("关联课程（可选）") }, singleLine = true, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth())
                OutlinedTextField(value = due, onValueChange = { due = it }, label = { Text("截止时间（如 12-28 23:59）") }, singleLine = true, shape = RoundedCornerShape(12.dp), modifier = Modifier.fillMaxWidth())
                Text("优先级", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = colors.textSecondary)
                SegmentedControl(
                    options = listOf("低优先级", "普通", "高优先级"),
                    selectedIndex = when {
                        priority >= 5 -> 2
                        priority <= 1 -> 0
                        else -> 1
                    },
                    onSelect = { idx -> priority = listOf(1, 3, 5)[idx] }
                )
                Button(
                    onClick = {
                        if (title.isNotBlank()) {
                            vm.upsertTodo(
                                TodoItem(
                                    id = target?.id ?: java.util.UUID.randomUUID().toString(),
                                    title = title.trim(),
                                    courseName = course.trim(),
                                    dueText = due.trim(),
                                    completed = target?.completed ?: false,
                                    priority = priority
                                )
                            )
                            showSheet = false
                        }
                    },
                    modifier = Modifier.fillMaxWidth().height(46.dp),
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid)
                ) {
                    Text(if (target == null) "添加任务" else "保存修改", color = Color.White, fontWeight = FontWeight.Bold)
                }
                Spacer(Modifier.height(14.dp))
            }
        }
    }
}
