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
import androidx.compose.foundation.shape.CircleShape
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
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.core.ExamItem
import com.tongji.daily.core.TodoItem
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.EmptyMascotView
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors
import java.text.SimpleDateFormat
import java.util.Locale

private fun examCountdownText(startTimeText: String): Pair<String, String> {
    val startPart = startTimeText.substringBefore("~").trim()
    val millis = runCatching {
        SimpleDateFormat("yyyy-MM-dd HH:mm", Locale.CHINA).parse(startPart)?.time
    }.getOrNull() ?: return "--" to ""
    val diff = millis - System.currentTimeMillis()
    if (diff <= 0L) return "已开始" to ""
    val totalMins = diff / 60_000L
    val days = totalMins / (60 * 24)
    val hours = (totalMins % (60 * 24)) / 60
    val mins = totalMins % 60
    return "${days}天" to "${hours}时${mins}分"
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

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
    ) {
        TopNavBar(title = "考试信息", subtitle = "倒计时自动更新", onBack = onBack) {
            IconButton(
                onClick = { showAdd = true },
                modifier = Modifier.size(36.dp).clip(CircleShape).background(colors.cardBg)
            ) {
                Icon(Icons.Rounded.Add, contentDescription = "添加考试", tint = colors.textPrimary)
            }
            IconButton(
                onClick = onOpenImportWeb,
                modifier = Modifier.size(36.dp).clip(CircleShape).background(colors.cardBg)
            ) {
                Icon(Icons.Rounded.CloudDownload, contentDescription = "同济1系统导入", tint = colors.accent)
            }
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
                    val (dStr, hmStr) = examCountdownText(exam.startTimeText)
                    TongjiCard {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(
                                modifier = Modifier
                                    .width(86.dp)
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(colors.accentSoft)
                                    .padding(vertical = 10.dp, horizontal = 6.dp),
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                Text(dStr, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = colors.success)
                                if (hmStr.isNotBlank()) {
                                    Text(hmStr, fontSize = 11.sp, fontWeight = FontWeight.Medium, color = colors.accent)
                                }
                            }
                            Spacer(Modifier.width(12.dp))
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text(exam.subject, fontSize = 16.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                                Text(exam.location.ifBlank { "考场待定" }, fontSize = 13.sp, color = colors.textSecondary)
                                Text(exam.startTimeText, fontSize = 12.sp, color = colors.textSecondary)
                            }
                            IconButton(onClick = { vm.deleteExam(exam.id) }) {
                                Icon(Icons.Rounded.Delete, null, tint = colors.danger, modifier = Modifier.size(20.dp))
                            }
                        }
                    }
                }
            }
        }
    }

    if (showAdd) {
        var subject by remember { mutableStateOf("") }
        var location by remember { mutableStateOf("") }
        var timeText by remember { mutableStateOf("2026-12-29 08:00~09:35") }
        AlertDialog(
            onDismissRequest = { showAdd = false },
            title = { Text("添加考试") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = subject, onValueChange = { subject = it }, label = { Text("考试科目*") }, singleLine = true)
                    OutlinedTextField(value = location, onValueChange = { location = it }, label = { Text("考场地点") }, singleLine = true)
                    OutlinedTextField(value = timeText, onValueChange = { timeText = it }, label = { Text("时间 (YYYY-MM-DD HH:mm~HH:mm)") }, singleLine = true)
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    if (subject.isNotBlank()) {
                        vm.upsertExam(ExamItem(subject = subject.trim(), location = location.trim(), startTimeText = timeText.trim()))
                        showAdd = false
                    }
                }) { Text("保存") }
            },
            dismissButton = { TextButton(onClick = { showAdd = false }) { Text("取消") } }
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

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
    ) {
        Column(modifier = Modifier.fillMaxSize()) {
            TopNavBar(title = "待办与作业", subtitle = "支持 Canvas 作业 DDL 与自建任务", onBack = onBack) {
                IconButton(
                    onClick = onOpenCanvasWeb,
                    modifier = Modifier.size(36.dp).clip(CircleShape).background(colors.cardBg)
                ) {
                    Icon(Icons.Rounded.CloudDownload, contentDescription = "打开 Canvas", tint = colors.accent)
                }
            }

            if (todos.isEmpty()) {
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    EmptyMascotView("今日无事一身轻~\n点击右下角 + 快速添加待办")
                }
            } else {
                LazyColumn(
                    contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 90.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    items(todos, key = { it.id }) { item ->
                        TongjiCard {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                IconButton(onClick = { vm.toggleTodo(item.id) }) {
                                    Icon(
                                        imageVector = if (item.completed) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked,
                                        contentDescription = null,
                                        tint = if (item.completed) colors.success else colors.accent
                                    )
                                }
                                Column(modifier = Modifier.weight(1f)) {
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
                                            color = colors.textSecondary
                                        )
                                    }
                                }
                                IconButton(onClick = { vm.deleteTodo(item.id) }) {
                                    Icon(Icons.Rounded.Delete, null, tint = colors.danger, modifier = Modifier.size(19.dp))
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
            title = { Text("新建待办 / 作业") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("任务标题*") }, singleLine = true)
                    OutlinedTextField(value = course, onValueChange = { course = it }, label = { Text("关联课程（可选）") }, singleLine = true)
                    OutlinedTextField(value = due, onValueChange = { due = it }, label = { Text("截止时间（如 12-18 23:59）") }, singleLine = true)
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    if (title.isNotBlank()) {
                        vm.upsertTodo(TodoItem(title = title.trim(), courseName = course.trim(), dueText = due.trim()))
                        showAdd = false
                    }
                }) { Text("添加") }
            },
            dismissButton = { TextButton(onClick = { showAdd = false }) { Text("取消") } }
        )
    }
}
