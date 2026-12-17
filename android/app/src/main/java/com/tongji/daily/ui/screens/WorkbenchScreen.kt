package com.tongji.daily.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Assignment
import androidx.compose.material.icons.rounded.Calculate
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Cloud
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.DirectionsBus
import androidx.compose.material.icons.rounded.Email
import androidx.compose.material.icons.rounded.FitnessCenter
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.MeetingRoom
import androidx.compose.material.icons.rounded.QrCodeScanner
import androidx.compose.material.icons.rounded.School
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Timer
import androidx.compose.material.icons.rounded.Verified
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.ui.components.EmptyMascotView
import com.tongji.daily.ui.components.SectionHeader
import com.tongji.daily.ui.components.TongjiCard
import com.tongji.daily.ui.components.mainTabContentPadding
import com.tongji.daily.ui.theme.LocalTongjiColors

data class WorkbenchLink(
    val title: String,
    val subtitle: String,
    val icon: ImageVector,
    val routeOrUrl: String,
    val isRoute: Boolean = false,
    val aliases: List<String> = emptyList(),
    val isBusDual: Boolean = false
)

@Composable
fun WorkbenchScreen(
    listState: LazyListState = rememberLazyListState(),
    onOpenRoute: (String) -> Unit,
    onOpenWeb: (title: String, url: String) -> Unit
) {
    val colors = LocalTongjiColors.current
    var query by remember { mutableStateOf("") }
    var showBusDialog by remember { mutableStateOf(false) }

    val quickTools = remember {
        listOf(
            WorkbenchLink("Canvas签到", "批量扫码点名", Icons.Rounded.QrCodeScanner, "canvas_home", true, listOf("点名", "BatchTJ", "canvas")),
            WorkbenchLink("本地课表", "11节次课表", Icons.Rounded.CalendarMonth, "schedule", true, listOf("课程表", "课表")),
            WorkbenchLink("待办作业", "Canvas DDL", Icons.Rounded.Assignment, "todos", true, listOf("作业", "DDL", "待办")),
            WorkbenchLink("同济绩点", "5.0绩点测算", Icons.Rounded.Calculate, "gpa", true, listOf("GPA", "保研", "绩点")),
            WorkbenchLink("专注自习", "沉浸番茄钟", Icons.Rounded.Timer, "focus", true, listOf("番茄钟", "自习")),
            WorkbenchLink("嘉定时刻表", "班车倒计时", Icons.Rounded.DirectionsBus, "bus", true, listOf("短驳车", "112路", "北安跨线", "班车"))
        )
    }

    val sections = remember {
        listOf(
            "教学服务" to listOf(
                WorkbenchLink("1系统教务", "选课与教务", Icons.Rounded.School, "https://1.tongji.edu.cn", false, listOf("一系统", "教务", "选课")),
                WorkbenchLink("Canvas平台", "课程与作业", Icons.Rounded.Language, "https://canvas.tongji.edu.cn", false, listOf("课程平台")),
                WorkbenchLink("四六级成绩", "CET 查询", Icons.Rounded.Verified, "https://cjcx.neea.edu.cn/html1/folder/21033/653-1.htm", false, listOf("CET", "英语"))
            ),
            "信息化服务" to listOf(
                WorkbenchLink("一卡通", "余额与充值", Icons.Rounded.CreditCard, "https://yikatong.tongji.edu.cn/", false, listOf("饭卡", "校园卡")),
                WorkbenchLink("同济邮箱", "学生邮箱", Icons.Rounded.Email, "https://mail.tongji.edu.cn", false, listOf("邮箱", "mail")),
                WorkbenchLink("同济云盘", "云端存储", Icons.Rounded.Cloud, "https://yunpan.tongji.edu.cn/anyshare/", false, listOf("网盘", "AnyShare"))
            ),
            "校园生活" to listOf(
                WorkbenchLink("空间预约", "研习室座位", Icons.Rounded.MeetingRoom, "https://space.tongji.edu.cn/h5/", false, listOf("图书馆", "研习室")),
                WorkbenchLink("体育场馆", "场馆在线约", Icons.Rounded.FitnessCenter, "https://stadium.tongji.edu.cn/", false, listOf("羽毛球", "游泳馆", "体育场馆预约")),
                WorkbenchLink("班车预约", "预约/时刻表", Icons.Rounded.DirectionsBus, "", false, listOf("校车", "嘉定", "四平"), isBusDual = true)
            )
        )
    }

    fun trigger(item: WorkbenchLink) {
        when {
            item.isBusDual -> showBusDialog = true
            item.isRoute -> onOpenRoute(item.routeOrUrl)
            else -> onOpenWeb(item.title, item.routeOrUrl)
        }
    }

    val q = query.trim().lowercase()
    val filteredAll = remember(q) {
        if (q.isEmpty()) emptyList()
        else (quickTools + sections.flatMap { it.second }).filter { item ->
            item.title.lowercase().contains(q) ||
                item.subtitle.lowercase().contains(q) ||
                item.aliases.any { it.lowercase().contains(q) }
        }
    }

    LazyColumn(
        state = listState,
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
        contentPadding = mainTabContentPadding(top = 14.dp, horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        item {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text(
                    text = "同济工作台",
                    fontSize = 23.sp,
                    lineHeight = 28.sp,
                    fontWeight = FontWeight.Bold,
                    color = colors.textPrimary
                )
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    placeholder = {
                        Text(
                            "搜索服务或别名（如 绩点、一卡通、112路）",
                            fontSize = 13.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    },
                    leadingIcon = { Icon(Icons.Rounded.Search, null, tint = colors.accent, modifier = Modifier.size(20.dp)) },
                    trailingIcon = if (query.isNotEmpty()) {
                        {
                            IconButton(onClick = { query = "" }) {
                                Icon(Icons.Rounded.Close, contentDescription = "清除", tint = colors.textSecondary, modifier = Modifier.size(18.dp))
                            }
                        }
                    } else null,
                    singleLine = true,
                    shape = RoundedCornerShape(16.dp),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedContainerColor = colors.cardBg,
                        unfocusedContainerColor = colors.cardBg,
                        focusedBorderColor = colors.accent,
                        unfocusedBorderColor = colors.border,
                        focusedTextColor = colors.textPrimary,
                        unfocusedTextColor = colors.textPrimary
                    ),
                    modifier = Modifier.fillMaxWidth()
                )
            }
        }

        if (q.isNotEmpty()) {
            item {
                TongjiCard {
                    SectionHeader("搜索结果", "${filteredAll.size} 项")
                    if (filteredAll.isEmpty()) {
                        EmptyMascotView("未找到匹配服务，换个关键词试试吧~")
                    } else {
                        filteredAll.forEachIndexed { idx, item ->
                            if (idx > 0) HorizontalDivider(color = colors.border, modifier = Modifier.padding(vertical = 2.dp))
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(12.dp))
                                    .clickable { trigger(item) }
                                    .padding(vertical = 10.dp, horizontal = 6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(12.dp)
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(36.dp)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(colors.accentSoft),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(item.icon, null, tint = colors.accent, modifier = Modifier.size(20.dp))
                                }
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(item.title, fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                                    Text(item.subtitle, fontSize = 12.sp, color = colors.textSecondary)
                                }
                            }
                        }
                    }
                }
            }
        } else {
            // 顶部同济蓝渐变 3×2 快捷工具 Bento 主卡
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(22.dp))
                        .background(
                            Brush.linearGradient(
                                colors = if (colors.isDark) {
                                    listOf(Color(0xFF1A3A6E), Color(0xFF0E2346))
                                } else {
                                    listOf(Color(0xFF1967D2), Color(0xFF0B4EA2))
                                }
                            )
                        )
                        .border(0.8.dp, Color.White.copy(alpha = if (colors.isDark) 0.14f else 0.18f), RoundedCornerShape(22.dp))
                        .padding(14.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            "快捷工具",
                            fontSize = 15.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color.White,
                            modifier = Modifier.weight(1f)
                        )
                        Text(
                            "原生直达",
                            fontSize = 10.5.sp,
                            fontWeight = FontWeight.Medium,
                            color = Color.White.copy(alpha = 0.88f),
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(Color.White.copy(alpha = 0.16f))
                                .padding(horizontal = 8.dp, vertical = 2.dp)
                        )
                    }
                    quickTools.chunked(3).forEach { rowItems ->
                        Row(horizontalArrangement = Arrangement.spacedBy(9.dp), modifier = Modifier.fillMaxWidth()) {
                            rowItems.forEach { item ->
                                Column(
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(16.dp))
                                        .background(Color.White.copy(alpha = 0.14f))
                                        .border(0.6.dp, Color.White.copy(alpha = 0.16f), RoundedCornerShape(16.dp))
                                        .clickable { trigger(item) }
                                        .padding(vertical = 12.dp, horizontal = 4.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(34.dp)
                                            .clip(RoundedCornerShape(10.dp))
                                            .background(Color.White.copy(alpha = 0.16f)),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Icon(item.icon, null, tint = Color.White, modifier = Modifier.size(20.dp))
                                    }
                                    Spacer(Modifier.height(7.dp))
                                    Text(
                                        text = item.title,
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = Color.White,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        textAlign = TextAlign.Center
                                    )
                                    Spacer(Modifier.height(1.dp))
                                    Text(
                                        text = item.subtitle,
                                        fontSize = 10.sp,
                                        color = Color.White.copy(alpha = 0.78f),
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        textAlign = TextAlign.Center
                                    )
                                }
                            }
                        }
                    }
                }
            }

            // 教学服务 / 信息化服务 / 校园生活 3×1 满行卡片
            sections.forEach { (secTitle, links) ->
                item {
                    TongjiCard {
                        SectionHeader(secTitle)
                        Row(horizontalArrangement = Arrangement.spacedBy(9.dp), modifier = Modifier.fillMaxWidth()) {
                            links.forEach { item ->
                                Column(
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(15.dp))
                                        .background(colors.innerBg)
                                        .border(0.7.dp, colors.border, RoundedCornerShape(15.dp))
                                        .clickable { trigger(item) }
                                        .padding(vertical = 13.dp, horizontal = 4.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(38.dp)
                                            .clip(RoundedCornerShape(12.dp))
                                            .background(colors.accentSoft),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Icon(item.icon, null, tint = colors.accent, modifier = Modifier.size(21.dp))
                                    }
                                    Spacer(Modifier.height(8.dp))
                                    Text(
                                        text = item.title,
                                        fontSize = 12.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = colors.textPrimary,
                                        textAlign = TextAlign.Center,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                    Spacer(Modifier.height(1.dp))
                                    Text(
                                        text = item.subtitle,
                                        fontSize = 10.sp,
                                        color = colors.textSecondary,
                                        textAlign = TextAlign.Center,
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

    if (showBusDialog) {
        AlertDialog(
            onDismissRequest = { showBusDialog = false },
            containerColor = colors.cardBg,
            title = { Text("班车预约与时刻表", fontWeight = FontWeight.Bold) },
            text = { Text("请选择前往同济一网通办预约校车，或直接查看嘉定校区实时发车时刻表。", color = colors.textSecondary) },
            confirmButton = {
                TextButton(onClick = {
                    showBusDialog = false
                    onOpenRoute("bus")
                }) { Text("实时时刻表", fontWeight = FontWeight.Bold) }
            },
            dismissButton = {
                TextButton(onClick = {
                    showBusDialog = false
                    onOpenWeb("一网通办预约", "https://all.tongji.edu.cn")
                }) { Text("一网通办预约") }
            }
        )
    }
}
