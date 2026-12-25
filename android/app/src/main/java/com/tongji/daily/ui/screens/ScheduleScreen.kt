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
import androidx.compose.foundation.layout.offset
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
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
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
import com.tongji.daily.ui.components.GlassActionPill
import com.tongji.daily.ui.components.GlassVariant
import com.tongji.daily.ui.components.ImmersiveAtmosphere
import com.tongji.daily.ui.components.LiquidGlassCard
import com.tongji.daily.ui.components.NavActionButton
import com.tongji.daily.ui.components.SheetHeaderBar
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

private fun hhmmMinutes(hhmm: String): Int {
    val p = hhmm.split(":")
    return (p.getOrNull(0)?.toIntOrNull() ?: 0) * 60 + (p.getOrNull(1)?.toIntOrNull() ?: 0)
}

/**
 * 计算当前时刻在 11 节次网格中的垂直偏移（以节次格数 0.0..11.0 计），不在上课时间段则返回 null。
 */
private fun currentTimeGridPosition(nowMin: Int): Float? {
    val firstStart = hhmmMinutes(TONGJI_BELL_SCHEDULE.first().start)
    val lastEnd = hhmmMinutes(TONGJI_BELL_SCHEDULE.last().end)
    if (nowMin < firstStart - 20 || nowMin > lastEnd + 20) return null
    for (i in TONGJI_BELL_SCHEDULE.indices) {
        val s = hhmmMinutes(TONGJI_BELL_SCHEDULE[i].start)
        val e = hhmmMinutes(TONGJI_BELL_SCHEDULE[i].end)
        if (nowMin in s..e) {
            return i + (nowMin - s).toFloat() / (e - s).coerceAtLeast(1).toFloat()
        }
        if (i + 1 < TONGJI_BELL_SCHEDULE.size) {
            val nextS = hhmmMinutes(TONGJI_BELL_SCHEDULE[i + 1].start)
            if (nowMin in e..nextS) {
                return (i + 1).toFloat()
            }
        }
    }
    return if (nowMin < firstStart) 0f else 11f
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ScheduleScreen(
    vm: AppStateViewModel,
    onBack: () -> Unit,
    onOpenImportWeb: () -> Unit
) {
    val colors = LocalTongjiColors.current
    val settings by vm.settings.collectAsState()
    val courses by vm.courses.collectAsState()
    val calStatus by vm.calendarStatus.collectAsState()

    var selectedWeek by remember { mutableIntStateOf(if (calStatus.currentWeek > 0) calStatus.currentWeek else 1) }
    var showOverviewSheet by remember { mutableStateOf(false) }
    var editingCourse by remember { mutableStateOf<CourseItem?>(null) }
    var showAddSheet by remember { mutableStateOf(false) }
    var prefillDay by remember { mutableIntStateOf(1) }
    var prefillPeriod by remember { mutableIntStateOf(1) }

    val weekCourses = remember(courses, selectedWeek) {
        courses.filter { it.weekOfTerm.contains(selectedWeek) }
    }

    val dayCols = remember {
        listOf(1 to "一", 2 to "二", 3 to "三", 4 to "四", 5 to "五", 6 to "六", 0 to "日")
    }
    val todayCal = remember { Calendar.getInstance() }
    val todayYear = todayCal.get(Calendar.YEAR)
    val todayMonth = todayCal.get(Calendar.MONTH)
    val todayDay = todayCal.get(Calendar.DAY_OF_MONTH)
    val nowMinutes = todayCal.get(Calendar.HOUR_OF_DAY) * 60 + todayCal.get(Calendar.MINUTE)
    val timeIndicatorPos = remember(nowMinutes) { currentTimeGridPosition(nowMinutes) }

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
            TopNavBar(
                title = "同济课表",
                subtitle = calStatus.semesterName,
                onBack = onBack
            ) {
                NavActionButton(Icons.Rounded.Add, "添加课程", colors.accent) {
                    prefillDay = 1
                    prefillPeriod = 1
                    editingCourse = null
                    showAddSheet = true
                }
            }

            // 1:1 复刻鸿蒙液态玻璃周次控制条（< 第X周 本周 > + 总览 + 导入）
            Box(modifier = Modifier.padding(horizontal = 14.dp, vertical = 4.dp)) {
                LiquidGlassCard(
                    radius = 22.dp,
                    contentPadding = PaddingValues(horizontal = 8.dp, vertical = 6.dp),
                    variant = GlassVariant.THIN
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        GlassActionPill(
                            icon = Icons.AutoMirrored.Rounded.KeyboardArrowLeft,
                            tint = if (selectedWeek > 1) colors.textPrimary else colors.textSecondary.copy(alpha = 0.4f),
                            height = 32.dp
                        ) {
                            if (selectedWeek > 1) selectedWeek--
                        }
                        Column(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(10.dp))
                                .clickable {
                                    if (calStatus.currentWeek > 0) selectedWeek = calStatus.currentWeek
                                }
                                .padding(vertical = 2.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(5.dp)
                            ) {
                                Text(
                                    text = "第 $selectedWeek 周",
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = colors.textPrimary
                                )
                                if (calStatus.currentWeek > 0 && selectedWeek == calStatus.currentWeek) {
                                    Text(
                                        text = "本周",
                                        fontSize = 10.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = Color.White,
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(999.dp))
                                            .background(colors.accentSolid)
                                            .padding(horizontal = 6.dp, vertical = 1.dp)
                                    )
                                }
                            }
                            Text(
                                text = if (calStatus.currentWeek > 0 && selectedWeek != calStatus.currentWeek) "点此回到本周" else "点击空白格快速加课",
                                fontSize = 10.sp,
                                color = colors.textSecondary
                            )
                        }
                        GlassActionPill(
                            icon = Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                            tint = if (selectedWeek < 20) colors.textPrimary else colors.textSecondary.copy(alpha = 0.4f),
                            height = 32.dp
                        ) {
                            if (selectedWeek < 20) selectedWeek++
                        }
                        GlassActionPill(
                            label = "总览",
                            icon = Icons.Rounded.ViewList,
                            tint = colors.textPrimary,
                            height = 32.dp
                        ) {
                            showOverviewSheet = true
                        }
                        GlassActionPill(
                            label = "导入",
                            icon = Icons.Rounded.CloudDownload,
                            tint = Color.White,
                            bgColor = colors.accentSolid,
                            borderColor = Color.Transparent,
                            height = 32.dp
                        ) {
                            onOpenImportWeb()
                        }
                    }
                }
            }

            Spacer(Modifier.height(4.dp))

            // 星期 + 公历日期表头（液态半透明条）
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(if (colors.isDark) Color(0xB8141C2B) else Color(0xCCFFFFFF))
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
                            .background(if (isToday) colors.accentSolid else Color.Transparent)
                            .padding(vertical = 3.dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        Text(
                            text = label,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                            color = if (isToday) Color.White else colors.textPrimary,
                            maxLines = 1
                        )
                        Text(
                            text = dateStr,
                            fontSize = 9.5.sp,
                            color = if (isToday) Color(0xE6FFFFFF) else colors.textSecondary,
                            maxLines = 1
                        )
                    }
                }
            }
            HorizontalDivider(color = colors.border.copy(alpha = 0.7f))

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
                            .background(if (colors.isDark) Color(0x88141C2B) else Color(0x88FFFFFF))
                    ) {
                        TONGJI_BELL_SCHEDULE.forEach { slot ->
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .height(rowHeight)
                                    .border(0.3.dp, colors.border.copy(alpha = 0.55f)),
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
                                .background(if (isTodayCol) colors.accent.copy(alpha = 0.05f) else Color.Transparent)
                        ) {
                            Column(modifier = Modifier.fillMaxSize()) {
                                repeat(11) { periodIdx ->
                                    Box(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .height(rowHeight)
                                            .border(0.25.dp, colors.border.copy(alpha = 0.45f))
                                            .clickable {
                                                prefillDay = dow
                                                prefillPeriod = periodIdx + 1
                                                editingCourse = null
                                                showAddSheet = true
                                            }
                                    )
                                }
                            }

                            dayCourses.forEach { course ->
                                val startP = (course.timeSpan.minOrNull() ?: 1).coerceIn(1, 11)
                                val endP = (course.timeSpan.maxOrNull() ?: startP).coerceIn(startP, 11)
                                val span = endP - startP + 1
                                val tileBg = parseColorSafe(course.colorHex, if (colors.isDark) 0.34f else 0.88f)
                                val tileBorder = parseColorSafe(course.colorHex, if (colors.isDark) 0.72f else 0.45f)
                                val titleColor = if (colors.isDark) Color(0xFFF8FAFC) else Color(0xFF0F172A)
                                val subColor = if (colors.isDark) Color(0xFFDCE6F5) else Color(0xCC1E293B)

                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(top = rowHeight * (startP - 1))
                                        .height(rowHeight * span)
                                        .padding(1.5.dp)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(tileBg)
                                        .border(0.8.dp, tileBorder, RoundedCornerShape(10.dp))
                                        .clickable {
                                            editingCourse = course
                                            showAddSheet = true
                                        }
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

                            // 今日当前时刻红线指示器（对齐鸿蒙 V2.0.3）
                            if (isTodayCol && timeIndicatorPos != null) {
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .offset(y = rowHeight * timeIndicatorPos - 3.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(6.dp)
                                            .clip(CircleShape)
                                            .background(colors.danger)
                                    )
                                    Box(
                                        modifier = Modifier
                                            .weight(1f)
                                            .height(1.6.dp)
                                            .background(colors.danger)
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // 课表总览底部弹窗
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
                SheetHeaderBar(title = "课表总览", onClose = { showOverviewSheet = false })
                Text(
                    "共 ${overview.size} 门课程 · 总学分 ${String.format(Locale.US, "%.1f", totalCredits)}",
                    fontSize = 12.sp,
                    color = colors.textSecondary,
                    modifier = Modifier.padding(bottom = 10.dp)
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

    // 新增 / 编辑课程底部弹窗（对齐鸿蒙 SheetHeaderBar 风格）
    if (showAddSheet) {
        CourseEditorSheet(
            initial = editingCourse,
            defaultDay = prefillDay,
            defaultPeriod = prefillPeriod,
            onDismiss = {
                showAddSheet = false
                editingCourse = null
            },
            onSave = { item ->
                vm.upsertCourse(item)
                showAddSheet = false
                editingCourse = null
            },
            onDelete = editingCourse?.let { cur ->
                {
                    vm.deleteCourse(cur.id)
                    showAddSheet = false
                    editingCourse = null
                }
            }
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun CourseEditorSheet(
    initial: CourseItem?,
    defaultDay: Int,
    defaultPeriod: Int,
    onDismiss: () -> Unit,
    onSave: (CourseItem) -> Unit,
    onDelete: (() -> Unit)?
) {
    val colors = LocalTongjiColors.current
    var name by remember(initial) { mutableStateOf(initial?.name ?: "") }
    var teacher by remember(initial) { mutableStateOf(initial?.teacher ?: "") }
    var location by remember(initial) { mutableStateOf(initial?.location ?: "") }
    var dayOfWeek by remember(initial) { mutableIntStateOf(initial?.dayOfWeek ?: defaultDay) }
    var startPeriod by remember(initial) { mutableIntStateOf(initial?.timeSpan?.minOrNull() ?: defaultPeriod) }
    var endPeriod by remember(initial) {
        mutableIntStateOf(initial?.timeSpan?.maxOrNull() ?: (defaultPeriod + 1).coerceAtMost(11))
    }
    var weeksExpr by remember(initial) { mutableStateOf(initial?.let { formatWeekRanges(it.weekOfTerm) } ?: "1-16") }
    var credits by remember(initial) { mutableStateOf(initial?.credits ?: "") }
    var selectedColor by remember(initial) {
        mutableStateOf(initial?.colorHex ?: COURSE_PRESET_COLORS.first())
    }

    val weekdayChoices = remember {
        listOf(1 to "一", 2 to "二", 3 to "三", 4 to "四", 5 to "五", 6 to "六", 0 to "日")
    }

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = colors.cardBg) {
        Column(
            verticalArrangement = Arrangement.spacedBy(10.dp),
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .imePadding()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 6.dp)
        ) {
            SheetHeaderBar(
                title = if (initial == null) "新增课程" else "编辑课程",
                actionLabel = if (onDelete != null) "删除" else "",
                actionDanger = true,
                onAction = onDelete,
                onClose = onDismiss
            )

            OutlinedTextField(
                value = name,
                onValueChange = { name = it },
                label = { Text("课程名称（必填）") },
                singleLine = true,
                shape = RoundedCornerShape(14.dp),
                modifier = Modifier.fillMaxWidth()
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = location,
                    onValueChange = { location = it },
                    label = { Text("教室地点") },
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.weight(1f)
                )
                OutlinedTextField(
                    value = teacher,
                    onValueChange = { teacher = it },
                    label = { Text("授课教师") },
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.weight(1f)
                )
            }

            Text("上课星期", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = colors.textSecondary)
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                weekdayChoices.forEach { (dow, lbl) ->
                    val active = dayOfWeek == dow
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .height(36.dp)
                            .clip(RoundedCornerShape(10.dp))
                            .background(if (active) colors.accentSolid else colors.innerBg)
                            .border(0.7.dp, if (active) colors.accentSolid else colors.border, RoundedCornerShape(10.dp))
                            .clickable { dayOfWeek = dow },
                        contentAlignment = Alignment.Center
                    ) {
                        Text(lbl, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = if (active) Color.White else colors.textPrimary)
                    }
                }
            }

            // 步进式节次选择（1:1 对齐鸿蒙 V2.0.4）
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                PeriodStepperCard(
                    title = "开始：第 $startPeriod 节 (${TONGJI_BELL_SCHEDULE[startPeriod - 1].start})",
                    onMinus = { if (startPeriod > 1) startPeriod-- },
                    onPlus = {
                        if (startPeriod < 11) {
                            startPeriod++
                            if (endPeriod < startPeriod) endPeriod = startPeriod
                        }
                    },
                    modifier = Modifier.weight(1f)
                )
                PeriodStepperCard(
                    title = "结束：第 $endPeriod 节 (${TONGJI_BELL_SCHEDULE[endPeriod - 1].end})",
                    onMinus = { if (endPeriod > startPeriod) endPeriod-- },
                    onPlus = { if (endPeriod < 11) endPeriod++ },
                    modifier = Modifier.weight(1f)
                )
            }

            Text("上课周次（支持 1-16、1-15单、2-16双）", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = colors.textSecondary)
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.horizontalScroll(rememberScrollState())) {
                listOf("1-16", "1-17", "1-15单", "2-16双", "1-8", "9-16").forEach { preset ->
                    Text(
                        text = preset,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Medium,
                        color = colors.accent,
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(colors.accentSoft)
                            .clickable { weeksExpr = preset }
                            .padding(horizontal = 10.dp, vertical = 5.dp)
                    )
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = weeksExpr,
                    onValueChange = { weeksExpr = it },
                    label = { Text("周次") },
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.weight(1.5f)
                )
                OutlinedTextField(
                    value = credits,
                    onValueChange = { credits = it },
                    label = { Text("学分") },
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.weight(0.9f)
                )
            }

            Text("课程颜色", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = colors.textSecondary)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.horizontalScroll(rememberScrollState())) {
                COURSE_PRESET_COLORS.forEach { hex ->
                    val active = selectedColor.equals(hex, ignoreCase = true)
                    Box(
                        modifier = Modifier
                            .size(30.dp)
                            .clip(CircleShape)
                            .background(parseColorSafe(hex))
                            .border(if (active) 2.2.dp else 0.7.dp, if (active) colors.textPrimary else colors.border, CircleShape)
                            .clickable { selectedColor = hex },
                        contentAlignment = Alignment.Center
                    ) {
                        if (active) Icon(Icons.Rounded.Check, null, tint = Color(0xFF0F172A), modifier = Modifier.size(16.dp))
                    }
                }
            }

            Spacer(Modifier.height(4.dp))
            Button(
                onClick = {
                    if (name.isBlank()) return@Button
                    val weeks = parseWeekExpression(weeksExpr).ifEmpty { (1..16).toList() }
                    onSave(
                        CourseItem(
                            id = initial?.id ?: java.util.UUID.randomUUID().toString(),
                            name = name.trim(),
                            teacher = teacher.trim(),
                            location = location.trim(),
                            dayOfWeek = dayOfWeek,
                            timeSpan = (startPeriod..endPeriod).toList(),
                            weekOfTerm = weeks,
                            colorHex = selectedColor,
                            credits = credits.trim()
                        )
                    )
                },
                modifier = Modifier.fillMaxWidth().height(48.dp),
                shape = RoundedCornerShape(999.dp),
                colors = ButtonDefaults.buttonColors(containerColor = colors.accentSolid)
            ) {
                Text("保存课程", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Bold)
            }
            Spacer(Modifier.height(14.dp))
        }
    }
}

@Composable
private fun PeriodStepperCard(
    title: String,
    onMinus: () -> Unit,
    onPlus: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = LocalTongjiColors.current
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(14.dp))
            .background(colors.innerBg)
            .border(0.6.dp, colors.border, RoundedCornerShape(14.dp))
            .padding(10.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Text(title, fontSize = 11.5.sp, color = colors.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            GlassActionPill(icon = Icons.AutoMirrored.Rounded.KeyboardArrowLeft, height = 30.dp, onClick = onMinus)
            GlassActionPill(icon = Icons.AutoMirrored.Rounded.KeyboardArrowRight, height = 30.dp, onClick = onPlus)
        }
    }
}
