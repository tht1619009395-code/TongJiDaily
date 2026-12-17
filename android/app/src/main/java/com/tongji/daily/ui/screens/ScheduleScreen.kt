package com.tongji.daily.ui.screens

import android.graphics.Color as AndroidColor
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.ViewList
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tongji.daily.core.COURSE_PRESET_COLORS
import com.tongji.daily.core.CourseItem
import com.tongji.daily.core.TONGJI_BELL_SCHEDULE
import com.tongji.daily.core.buildSemesterCourseOverview
import com.tongji.daily.core.extractCourseRgb
import com.tongji.daily.core.formatWeekRanges
import com.tongji.daily.core.parseWeekExpression
import com.tongji.daily.data.AppStateViewModel
import com.tongji.daily.ui.components.EmptyMascotView
import com.tongji.daily.ui.components.NavActionButton
import com.tongji.daily.ui.components.TopNavBar
import com.tongji.daily.ui.theme.LocalTongjiColors
import java.util.Calendar
import java.util.Locale

private const val DAY_MS = 24L * 60L * 60L * 1000L

private fun parseColorSafe(hex: String, alphaFraction: Float = 1f): Color {
    val rgb = extractCourseRgb(hex)
    val c = runCatching { AndroidColor.parseColor(rgb) }.getOrDefault(0xFF2563EB.toInt())
    return Color(c).copy(alpha = alphaFraction)
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ScheduleScreen(
    vm: AppStateViewModel,
    onBack: () -> Unit,
    onOpenImportWeb: () -> Unit
) {
    val colors = LocalTongjiColors.current
    val courses by vm.courses.collectAsState()
    val calStatus by vm.calendarStatus.collectAsState()

    var selectedWeek by remember { mutableIntStateOf(if (calStatus.currentWeek > 0) calStatus.currentWeek else 1) }
    var showOverviewSheet by remember { mutableStateOf(false) }
    var editingCourse by remember { mutableStateOf<CourseItem?>(null) }
    var showAddDialog by remember { mutableStateOf(false) }
    var prefillDay by remember { mutableIntStateOf(1) }
    var prefillPeriod by remember { mutableIntStateOf(1) }

    val weekCourses = remember(courses, selectedWeek) {
        courses.filter { it.weekOfTerm.contains(selectedWeek) }
    }

    // 同济教学周以周一为首日：一(1) 二(2) 三(3) 四(4) 五(5) 六(6) 日(0)
    val dayCols = remember {
        listOf(1 to "一", 2 to "二", 3 to "三", 4 to "四", 5 to "五", 6 to "六", 0 to "日")
    }
    val todayCal = remember { Calendar.getInstance() }
    val todayYear = todayCal.get(Calendar.YEAR)
    val todayMonth = todayCal.get(Calendar.MONTH)
    val todayDay = todayCal.get(Calendar.DAY_OF_MONTH)

    // 计算当前所选周每天对应的公历日期
    val weekDates = remember(calStatus.sundayBeginTimeMs, selectedWeek) {
        val weekMondayMs = calStatus.sundayBeginTimeMs + DAY_MS + (selectedWeek - 1L) * 7L * DAY_MS
        (0..6).map { offset ->
            val c = Calendar.getInstance().apply { timeInMillis = weekMondayMs + offset * DAY_MS }
            val m = c.get(Calendar.MONTH) + 1
            val d = c.get(Calendar.DAY_OF_MONTH)
            val isToday = c.get(Calendar.YEAR) == todayYear && c.get(Calendar.MONTH) == todayMonth && d == todayDay
            Triple("$m/$d", isToday, c.get(Calendar.DAY_OF_WEEK) - 1)
        }
    }

    val rowHeight = 62.dp

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.pageBg)
            .navigationBarsPadding()
    ) {
        TopNavBar(
            title = calStatus.semesterName,
            subtitle = "11 节次本地课表 · 点击空白格可快速加课",
            onBack = onBack
        ) {
            NavActionButton(Icons.Rounded.ViewList, "课表总览", colors.accent) { showOverviewSheet = true }
            NavActionButton(Icons.Rounded.Add, "添加课程", colors.textPrimary) {
                prefillDay = 1
                prefillPeriod = 1
                showAddDialog = true
            }
            NavActionButton(Icons.Rounded.CloudDownload, "同济1系统导入", colors.accent, onOpenImportWeb)
        }

        // 周次切换条
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 14.dp, vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            IconButton(
                onClick = { if (selectedWeek > 1) selectedWeek-- },
                enabled = selectedWeek > 1
            ) {
                Icon(
                    Icons.AutoMirrored.Rounded.KeyboardArrowLeft,
                    contentDescription = "上一周",
                    tint = if (selectedWeek > 1) colors.textPrimary else colors.textSecondary.copy(alpha = 0.4f)
                )
            }
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                modifier = Modifier
                    .clip(RoundedCornerShape(999.dp))
                    .background(colors.accentSoft)
                    .clickable {
                        if (calStatus.currentWeek > 0) selectedWeek = calStatus.currentWeek
                    }
                    .padding(horizontal = 16.dp, vertical = 6.dp)
            ) {
                Text(
                    text = "第 $selectedWeek 周",
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Bold,
                    color = colors.accent
                )
                if (calStatus.currentWeek > 0 && selectedWeek == calStatus.currentWeek) {
                    Text(
                        text = "本周",
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(colors.accent)
                            .padding(horizontal = 6.dp, vertical = 1.dp)
                    )
                } else if (calStatus.currentWeek > 0) {
                    Text("点此回本周", fontSize = 11.sp, color = colors.textSecondary)
                }
            }
            IconButton(
                onClick = { if (selectedWeek < 20) selectedWeek++ },
                enabled = selectedWeek < 20
            ) {
                Icon(
                    Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                    contentDescription = "下一周",
                    tint = if (selectedWeek < 20) colors.textPrimary else colors.textSecondary.copy(alpha = 0.4f)
                )
            }
        }

        // 星期 + 公历日期表头（高亮今天）
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .background(colors.cardBg)
                .padding(vertical = 7.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "节次",
                fontSize = 11.sp,
                fontWeight = FontWeight.Medium,
                color = colors.textSecondary,
                textAlign = TextAlign.Center,
                modifier = Modifier.width(44.dp)
            )
            dayCols.forEachIndexed { colIdx, (_, label) ->
                val (dateStr, isToday, _) = weekDates[colIdx]
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .padding(horizontal = 2.dp)
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (isToday) colors.accentSoft else Color.Transparent)
                        .padding(vertical = 3.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text(
                        text = "周$label",
                        fontSize = 11.5.sp,
                        fontWeight = if (isToday) FontWeight.Bold else FontWeight.SemiBold,
                        color = if (isToday) colors.accent else colors.textPrimary,
                        maxLines = 1
                    )
                    Text(
                        text = dateStr,
                        fontSize = 9.5.sp,
                        fontWeight = if (isToday) FontWeight.SemiBold else FontWeight.Normal,
                        color = if (isToday) colors.accent else colors.textSecondary,
                        maxLines = 1
                    )
                }
            }
        }
        HorizontalDivider(color = colors.border)

        // 11 节次滚动网格
        Box(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
        ) {
            Row(modifier = Modifier.fillMaxWidth()) {
                // 左侧 11 节次时间列
                Column(
                    modifier = Modifier
                        .width(44.dp)
                        .background(colors.cardBg.copy(alpha = 0.65f))
                ) {
                    TONGJI_BELL_SCHEDULE.forEach { slot ->
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(rowHeight)
                                .border(0.3.dp, colors.border.copy(alpha = 0.7f)),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.Center
                        ) {
                            Text(
                                text = "${slot.period}",
                                fontSize = 13.sp,
                                lineHeight = 15.sp,
                                fontWeight = FontWeight.Bold,
                                color = colors.textPrimary
                            )
                            Spacer(Modifier.height(1.dp))
                            Text(slot.start, fontSize = 9.sp, lineHeight = 11.sp, color = colors.textSecondary)
                            Text(slot.end, fontSize = 9.sp, lineHeight = 11.sp, color = colors.textSecondary)
                        }
                    }
                }

                // 7 天课程列
                dayCols.forEachIndexed { colIdx, (dow, _) ->
                    val isTodayCol = weekDates[colIdx].second
                    val dayCourses = weekCourses.filter { it.dayOfWeek == dow }
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .height(rowHeight * 11)
                            .background(if (isTodayCol) colors.accent.copy(alpha = 0.035f) else Color.Transparent)
                    ) {
                        Column(modifier = Modifier.fillMaxSize()) {
                            repeat(11) { periodIdx ->
                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .height(rowHeight)
                                        .border(0.25.dp, colors.border.copy(alpha = 0.5f))
                                        .clickable {
                                            prefillDay = dow
                                            prefillPeriod = periodIdx + 1
                                            showAddDialog = true
                                        }
                                )
                            }
                        }

                        dayCourses.forEach { course ->
                            val startP = (course.timeSpan.minOrNull() ?: 1).coerceIn(1, 11)
                            val endP = (course.timeSpan.maxOrNull() ?: startP).coerceIn(startP, 11)
                            val span = endP - startP + 1
                            // 严格复用鸿蒙深浅模式高对比度配色方案
                            val tileBg = parseColorSafe(course.colorHex, if (colors.isDark) 0.30f else 0.86f)
                            val tileBorder = parseColorSafe(course.colorHex, if (colors.isDark) 0.70f else 0.42f)
                            val titleColor = if (colors.isDark) Color(0xFFF8FAFC) else Color(0xFF0F172A)
                            val subColor = if (colors.isDark) Color(0xFFDCE6F5) else Color(0xCC1E293B)

                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(top = rowHeight * (startP - 1))
                                    .height(rowHeight * span)
                                    .padding(1.5.dp)
                                    .clip(RoundedCornerShape(9.dp))
                                    .background(tileBg)
                                    .border(0.8.dp, tileBorder, RoundedCornerShape(9.dp))
                                    .clickable { editingCourse = course }
                                    .padding(horizontal = 3.dp, vertical = 4.dp),
                                contentAlignment = Alignment.Center
                            ) {
                                Column(
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.Center
                                ) {
                                    Text(
                                        text = course.name,
                                        fontSize = 11.sp,
                                        lineHeight = 13.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = titleColor,
                                        textAlign = TextAlign.Center,
                                        maxLines = if (span >= 2) 3 else 2,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                    if (course.location.isNotBlank()) {
                                        Spacer(Modifier.height(2.dp))
                                        Text(
                                            text = "@${course.location}",
                                            fontSize = 9.sp,
                                            lineHeight = 11.sp,
                                            color = subColor,
                                            textAlign = TextAlign.Center,
                                            maxLines = 2,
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

    // 课表总览弹窗
    if (showOverviewSheet) {
        val overview = remember(courses, calStatus.currentWeek) {
            buildSemesterCourseOverview(courses, calStatus.currentWeek)
        }
        var filterKey by remember { mutableStateOf("all") }
        var searchKey by remember { mutableStateOf("") }
        val filtered = remember(overview, filterKey, searchKey) {
            overview.filter { g ->
                val matchFilter = when (filterKey) {
                    "thisWeek" -> g.hasClassThisWeek
                    "upcoming" -> g.status != "finished"
                    "finished" -> g.status == "finished"
                    else -> true
                }
                val q = searchKey.trim().lowercase()
                val matchSearch = q.isEmpty() || g.name.lowercase().contains(q) || g.teacher.lowercase().contains(q)
                matchFilter && matchSearch
            }
        }
        val totalCredits = overview.sumOf { it.credits.toDoubleOrNull() ?: 0.0 }

        ModalBottomSheet(onDismissRequest = { showOverviewSheet = false }, containerColor = colors.cardBg) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .fillMaxHeight(0.84f)
                    .navigationBarsPadding()
                    .padding(horizontal = 16.dp)
            ) {
                Text("课表总览", fontSize = 19.sp, fontWeight = FontWeight.Bold, color = colors.textPrimary)
                Text(
                    "共 ${overview.size} 门课程 · 总学分 ${String.format(Locale.US, "%.1f", totalCredits)}",
                    fontSize = 12.sp,
                    color = colors.textSecondary,
                    modifier = Modifier.padding(top = 2.dp, bottom = 10.dp)
                )
                OutlinedTextField(
                    value = searchKey,
                    onValueChange = { searchKey = it },
                    placeholder = { Text("搜索课程名或授课教师", fontSize = 13.sp) },
                    trailingIcon = if (searchKey.isNotEmpty()) {
                        {
                            IconButton(onClick = { searchKey = "" }) {
                                Icon(Icons.Rounded.Close, contentDescription = "清除", modifier = Modifier.size(18.dp))
                            }
                        }
                    } else null,
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth()
                )
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState())
                        .padding(vertical = 8.dp)
                ) {
                    listOf("all" to "全部", "thisWeek" to "本周有课", "upcoming" to "未结课", "finished" to "已结课").forEach { (k, label) ->
                        FilterChip(
                            selected = filterKey == k,
                            onClick = { filterKey = k },
                            label = { Text(label, fontSize = 12.sp, maxLines = 1) }
                        )
                    }
                }
                if (filtered.isEmpty()) {
                    EmptyMascotView("暂无符合条件的课程")
                } else {
                    LazyColumn(
                        contentPadding = PaddingValues(bottom = 18.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        items(filtered) { group ->
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(colors.innerBg)
                                    .border(0.7.dp, colors.border, RoundedCornerShape(14.dp))
                                    .clickable {
                                        selectedWeek = group.firstWeek
                                        showOverviewSheet = false
                                    }
                                    .padding(12.dp),
                                verticalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Box(
                                        modifier = Modifier
                                            .size(10.dp)
                                            .clip(CircleShape)
                                            .background(parseColorSafe(group.colorHex))
                                    )
                                    Spacer(Modifier.width(8.dp))
                                    Text(
                                        group.name,
                                        fontSize = 15.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = colors.textPrimary,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.weight(1f)
                                    )
                                    Spacer(Modifier.width(6.dp))
                                    Text(
                                        text = group.weeksSummary,
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = colors.accent,
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(8.dp))
                                            .background(colors.accentSoft)
                                            .padding(horizontal = 8.dp, vertical = 2.dp)
                                    )
                                }
                                if (group.teacher.isNotBlank() || group.credits.isNotBlank()) {
                                    Text(
                                        listOfNotNull(
                                            group.teacher.takeIf { it.isNotBlank() }?.let { "教师：$it" },
                                            group.credits.takeIf { it.isNotBlank() }?.let { "${it}学分" }
                                        ).joinToString(" · "),
                                        fontSize = 12.sp,
                                        color = colors.textSecondary
                                    )
                                }
                                group.slots.forEach { slot ->
                                    Text(
                                        "${slot.dayLabel} ${slot.periodsLabel} (${slot.timeRange}) · ${slot.location} · ${slot.weeksText}",
                                        fontSize = 11.5.sp,
                                        color = colors.textSecondary
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // 添加 / 编辑课程对话框
    if (showAddDialog || editingCourse != null) {
        CourseEditorDialog(
            initial = editingCourse,
            defaultDay = prefillDay,
            defaultPeriod = prefillPeriod,
            onDismiss = {
                showAddDialog = false
                editingCourse = null
            },
            onSave = { item ->
                vm.upsertCourse(item)
                showAddDialog = false
                editingCourse = null
            },
            onDelete = editingCourse?.let { cur ->
                {
                    vm.deleteCourse(cur.id)
                    editingCourse = null
                }
            }
        )
    }
}

@Composable
private fun CourseEditorDialog(
    initial: CourseItem?,
    defaultDay: Int,
    defaultPeriod: Int,
    onDismiss: () -> Unit,
    onSave: (CourseItem) -> Unit,
    onDelete: (() -> Unit)?
) {
    val colors = LocalTongjiColors.current
    var name by remember { mutableStateOf(initial?.name ?: "") }
    var teacher by remember { mutableStateOf(initial?.teacher ?: "") }
    var location by remember { mutableStateOf(initial?.location ?: "") }
    var dayOfWeek by remember { mutableIntStateOf(initial?.dayOfWeek ?: defaultDay) }
    var startPeriod by remember { mutableStateOf((initial?.timeSpan?.minOrNull() ?: defaultPeriod).toString()) }
    var endPeriod by remember {
        mutableStateOf((initial?.timeSpan?.maxOrNull() ?: (defaultPeriod + 1).coerceAtMost(11)).toString())
    }
    var weeksExpr by remember { mutableStateOf(initial?.let { formatWeekRanges(it.weekOfTerm) } ?: "1-16周") }
    var credits by remember { mutableStateOf(initial?.credits ?: "") }
    var selectedColor by remember {
        mutableStateOf(initial?.colorHex ?: COURSE_PRESET_COLORS.first())
    }

    val weekdayChoices = remember {
        listOf(1 to "一", 2 to "二", 3 to "三", 4 to "四", 5 to "五", 6 to "六", 0 to "日")
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = colors.cardBg,
        title = {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(if (initial == null) "添加课程" else "编辑课程", fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                if (onDelete != null) {
                    IconButton(onClick = onDelete) {
                        Icon(Icons.Rounded.Delete, contentDescription = "删除", tint = colors.danger)
                    }
                }
            }
        },
        text = {
            Column(
                verticalArrangement = Arrangement.spacedBy(10.dp),
                modifier = Modifier
                    .verticalScroll(rememberScrollState())
                    .imePadding()
            ) {
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("课程名称*") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                OutlinedTextField(
                    value = location,
                    onValueChange = { location = it },
                    label = { Text("上课地点（如 嘉定博楼B213）") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = teacher,
                        onValueChange = { teacher = it },
                        label = { Text("授课教师") },
                        singleLine = true,
                        modifier = Modifier.weight(1.4f)
                    )
                    OutlinedTextField(
                        value = credits,
                        onValueChange = { credits = it },
                        label = { Text("学分") },
                        singleLine = true,
                        modifier = Modifier.weight(0.8f)
                    )
                }

                // 可视化星期选择器（替代手动输入 0-6 数字）
                Text("上课星期", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = colors.textSecondary)
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(5.dp)
                ) {
                    weekdayChoices.forEach { (dow, lbl) ->
                        val active = dayOfWeek == dow
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(34.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(if (active) colors.accent else colors.innerBg)
                                .border(0.7.dp, if (active) colors.accent else colors.border, RoundedCornerShape(10.dp))
                                .clickable { dayOfWeek = dow },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = lbl,
                                fontSize = 12.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = if (active) Color.White else colors.textPrimary
                            )
                        }
                    }
                }

                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = startPeriod,
                        onValueChange = { startPeriod = it },
                        label = { Text("开始节 (1-11)") },
                        modifier = Modifier.weight(1f),
                        singleLine = true
                    )
                    OutlinedTextField(
                        value = endPeriod,
                        onValueChange = { endPeriod = it },
                        label = { Text("结束节 (1-11)") },
                        modifier = Modifier.weight(1f),
                        singleLine = true
                    )
                }

                OutlinedTextField(
                    value = weeksExpr,
                    onValueChange = { weeksExpr = it },
                    label = { Text("周数（如 1-16周 / 1-15单周）") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Row(
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    modifier = Modifier.horizontalScroll(rememberScrollState())
                ) {
                    listOf("1-16周", "1-8周", "9-16周", "1-15单周", "2-16双周").forEach { preset ->
                        Text(
                            text = preset,
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Medium,
                            color = colors.accent,
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(colors.accentSoft)
                                .clickable { weeksExpr = preset }
                                .padding(horizontal = 9.dp, vertical = 4.dp)
                        )
                    }
                }

                // 课程色板选择
                Text("卡片配色", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = colors.textSecondary)
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier.horizontalScroll(rememberScrollState())
                ) {
                    COURSE_PRESET_COLORS.forEach { hex ->
                        val active = selectedColor.equals(hex, ignoreCase = true)
                        Box(
                            modifier = Modifier
                                .size(28.dp)
                                .clip(CircleShape)
                                .background(parseColorSafe(hex))
                                .border(if (active) 2.dp else 0.7.dp, if (active) colors.textPrimary else colors.border, CircleShape)
                                .clickable { selectedColor = hex },
                            contentAlignment = Alignment.Center
                        ) {
                            if (active) {
                                Icon(Icons.Rounded.Check, contentDescription = null, tint = Color(0xFF0F172A), modifier = Modifier.size(16.dp))
                            }
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = {
                if (name.isBlank()) return@TextButton
                val sp = (startPeriod.toIntOrNull() ?: 1).coerceIn(1, 11)
                val ep = (endPeriod.toIntOrNull() ?: sp).coerceIn(sp, 11)
                val weeks = parseWeekExpression(weeksExpr).ifEmpty { (1..16).toList() }
                onSave(
                    CourseItem(
                        id = initial?.id ?: java.util.UUID.randomUUID().toString(),
                        name = name.trim(),
                        teacher = teacher.trim(),
                        location = location.trim(),
                        dayOfWeek = dayOfWeek,
                        timeSpan = (sp..ep).toList(),
                        weekOfTerm = weeks,
                        colorHex = selectedColor,
                        credits = credits.trim()
                    )
                )
            }) { Text("保存", fontWeight = FontWeight.Bold) }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("取消") }
        }
    )
}
