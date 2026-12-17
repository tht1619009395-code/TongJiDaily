package com.tongji.daily.ui.screens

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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.core.ExamItem
import com.tongji.daily.core.TodoItem
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.EmptyMascotView
import com.tongji.daily.ui.components.NavActionButton
import com.tongji.daily.ui.components.SegmentedControl
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors
import java.text.SimpleDateFormat
import java.util.Locale

private data class ExamCountdownInfo(val daysText: String, val subText: String, val urgency: Int) // 0=normal, 1=soon, 2=urgent

private fun examCountdownInfo(startTimeText: String): ExamCountdownInfo {
    val startPart = startTimeText.substringBefore("~").trim()
    val millis = runCatching {
        SimpleDateFormat("yyyy-MM-dd HH:mm", Locale.CHINA).parse(startPart)?.time
    }.getOrNull() ?: return ExamCountdownInfo("--", "", 0)
    val diff = millis - System.currentTimeMillis()
    if (diff <= 0L) return ExamCountdownInfo("已开始", "", 2)
    val totalMins = diff / 60_000L
    val days = totalMins / (60 * 24)
    val hours = (totalMins % (60 * 24)) / 60
    val mins = totalMins % 60
    val urgency = when {
        days < 3 -> 2
        days < 7 -> 1
        else -> 0
    }
    return ExamCountdownInfo("${days}天", "${hours}时${mins}分", urgency)
}

@Composable
fun ExamScreen(
    vm: AppStateViewModel,
    onBack: () -> Unit,
    onOpenImportWeb: () -> Unit
) {
    val colors = LocalTongjiColors.current
    val exams by vm.exams.collectAsState()
    var showAdd by remember { mutableStateOf(false) }
    var editingExam by remember { mutableStateOf<ExamItem?>(null) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
    ) {
        TopNavBar(title = "考试信息", subtitle = "倒计时自动更新 · 点击卡片可编辑", onBack = onBack) {
            NavActionButton(Icons.Rounded.Add, "添加考试", colors.textPrimary) { showAdd = true }
            NavActionButton(Icons.Rounded.CloudDownload, "同济1系统导入", colors.accent, onOpenImportWeb)
        }

        if (exams.isEmpty()) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                EmptyMascotView("锵锵 最近——没·考·试！\n可点击右上角添加或从同济 1 系统导入")
            }
        } else {
            LazyColumn(
                contentPadding = PaddingValues(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                items(exams, key = { it.id }) { exam ->
                    val cd = examCountdownInfo(exam.startTimeText)
                    val tileBg = when (cd.urgency) {
                        2 -> colors.dangerSoft
                        1 -> colors.warningSoft
                        else -> colors.accentSoft
                    }
                    val tilePrimary = when (cd.urgency) {
                        2 -> colors.danger
                        1 -> colors.warning
                        else -> colors.accent
                    }
                    TongjiCard(onClick = { editingExam = exam }) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(
                                modifier = Modifier
                                    .width(84.dp)
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(tileBg)
                                    .padding(vertical = 10.dp, horizontal = 6.dp),
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                Text(cd.daysText, fontSize = 19.sp, fontWeight = FontWeight.Bold, color = tilePrimary, maxLines = 1)
                                if (cd.subText.isNotBlank()) {
                                    Text(cd.subText, fontSize = 10.5.sp, fontWeight = FontWeight.Medium, color = tilePrimary.copy(alpha = 0.85f), maxLines = 1)
                                }
                            }
                            Spacer(Modifier.width(12.dp))
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text(exam.subject, fontSize = 15.5.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text(exam.location.ifBlank { "考场待定" }, fontSize = 12.5.sp, color = colors.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text(exam.startTimeText, fontSize = 11.5.sp, color = colors.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            }
                            IconButton(onClick = { vm.deleteExam(exam.id) }) {
                                Icon(Icons.Rounded.Delete, contentDescription = "删除", tint = colors.danger, modifier = Modifier.size(19.dp))
                            }
                        }
                    }
                }
            }
        }
    }

    if (showAdd || editingExam != null) {
        val target = editingExam
        var subject by remember(target) { mutableStateOf(target?.subject ?: "") }
        var location by remember(target) { mutableStateOf(target?.location ?: "") }
        var timeText by remember(target) { mutableStateOf(target?.startTimeText ?: "2026-12-29 08:00~09:35") }
        AlertDialog(
            onDismissRequest = {
                showAdd = false
                editingExam = null
            },
            containerColor = colors.cardBg,
            title = { Text(if (target == null) "添加考试" else "编辑考试", fontWeight = FontWeight.Bold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedTextField(value = subject, onValueChange = { subject = it }, label = { Text("考试科目*") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = location, onValueChange = { location = it }, label = { Text("考场地点") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = timeText, onValueChange = { timeText = it }, label = { Text("时间 (YYYY-MM-DD HH:mm~HH:mm)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    if (subject.isNotBlank()) {
                        vm.upsertExam(
                            ExamItem(
                                id = target?.id ?: java.util.UUID.randomUUID().toString(),
                                subject = subject.trim(),
                                location = location.trim(),
                                startTimeText = timeText.trim()
                            )
                        )
                        showAdd = false
                        editingExam = null
                    }
                }) { Text("保存", fontWeight = FontWeight.Bold) }
            },
            dismissButton = {
                TextButton(onClick = {
                    showAdd = false
                    editingExam = null
                }) { Text("取消") }
            }
        )
    }
}

@Composable
fun TodoScreen(
    vm: AppStateViewModel,
    onBack: () -> Unit,
    onOpenCanvasWeb: () -> Unit
) {
    val colors = LocalTongjiColors.current
    val todos by vm.todos.collectAsState()
    var showAdd by remember { mutableStateOf(false) }
    var filterTab by remember { mutableIntStateOf(0) } // 0=待完成, 1=全部, 2=已完成

    val filtered = remember(todos, filterTab) {
        when (filterTab) {
            0 -> todos.filter { !it.completed }
            2 -> todos.filter { it.completed }
            else -> todos
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
    ) {
        Column(modifier = Modifier.fillMaxSize()) {
            TopNavBar(title = "待办与作业", subtitle = "支持 Canvas 作业 DDL 与自建任务", onBack = onBack) {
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
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    EmptyMascotView(
                        when (filterTab) {
                            2 -> "还没有已完成的任务哦~"
                            else -> "今日无事一身轻~\n点击右下角 + 快速添加待办"
                        }
                    )
                }
            } else {
                LazyColumn(
                    contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 10.dp, bottom = 92.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    items(filtered, key = { it.id }) { item ->
                        TongjiCard(
                            contentPadding = PaddingValues(horizontal = 10.dp, vertical = 10.dp),
                            onClick = { vm.toggleTodo(item.id) }
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                IconButton(onClick = { vm.toggleTodo(item.id) }) {
                                    Icon(
                                        imageVector = if (item.completed) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked,
                                        contentDescription = null,
                                        tint = if (item.completed) colors.success else colors.accent
                                    )
                                }
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                    Text(
                                        text = item.title,
                                        fontSize = 15.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = if (item.completed) colors.textSecondary else colors.textPrimary,
                                        textDecoration = if (item.completed) TextDecoration.LineThrough else TextDecoration.None
                                    )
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
            onClick = { showAdd = true },
            containerColor = colors.accent,
            contentColor = Color.White,
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .padding(20.dp)
        ) {
            Icon(Icons.Rounded.Add, contentDescription = "新建待办")
        }
    }

    if (showAdd) {
        var title by remember { mutableStateOf("") }
        var course by remember { mutableStateOf("") }
        var due by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { showAdd = false },
            containerColor = colors.cardBg,
            title = { Text("新建待办 / 作业", fontWeight = FontWeight.Bold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("任务标题*") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = course, onValueChange = { course = it }, label = { Text("关联课程（可选）") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = due, onValueChange = { due = it }, label = { Text("截止时间（如 12-18 23:59）") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    if (title.isNotBlank()) {
                        vm.upsertTodo(TodoItem(title = title.trim(), courseName = course.trim(), dueText = due.trim()))
                        showAdd = false
                    }
                }) { Text("添加", fontWeight = FontWeight.Bold) }
            },
            dismissButton = { TextButton(onClick = { showAdd = false }) { Text("取消") } }
        )
    }
}
