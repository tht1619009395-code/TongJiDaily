package com.tongji.daily.core

import java.util.UUID

/**
 * 课程、考试、待办数据模型与同济周次解析 / 课表总览纯函数引擎。
 * 100% 对齐鸿蒙版 TongjiScheduleParser.ets & TongjiScheduleOverview.ets。
 */
data class CourseItem(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val teacher: String = "",
    val location: String = "",
    val dayOfWeek: Int, // 0=周日, 1=周一 .. 6=周六（与鸿蒙版一致）
    val timeSpan: List<Int>, // 1..11
    val weekOfTerm: List<Int>, // 1..20
    val colorHex: String = "#3B82F6",
    val priority: Int = 5,
    val credits: String = ""
)

data class ExamItem(
    val id: String = UUID.randomUUID().toString(),
    val subject: String,
    val type: String = "期末考试",
    val location: String = "",
    val startTimeText: String, // YYYY-MM-DD HH:mm~HH:mm
    val note: String = ""
)

data class TodoItem(
    val id: String = UUID.randomUUID().toString(),
    val title: String,
    val detail: String = "",
    val courseName: String = "",
    val dueText: String = "",
    val channel: String = "自建", // "Canvas" | "自建"
    val completed: Boolean = false,
    val priority: Int = 3
)

data class CourseOverviewSlot(
    val courseId: String,
    val dayOfWeek: Int,
    val dayLabel: String,
    val periodsLabel: String,
    val timeRange: String,
    val location: String,
    val weeksText: String,
    val weekCount: Int,
    val firstWeek: Int
)

data class CourseOverviewGroup(
    val name: String,
    val teacher: String,
    val credits: String,
    val colorHex: String,
    val allWeeks: List<Int>,
    val weeksSummary: String,
    val weekCount: Int,
    val status: String, // "active" | "upcoming" | "finished"
    val hasClassThisWeek: Boolean,
    val firstWeek: Int,
    val slots: List<CourseOverviewSlot>
)

val COURSE_PRESET_COLORS: List<String> = listOf(
    "#2563EB", "#0284C7", "#0D9488", "#16A34A",
    "#D97706", "#EA580C", "#E11D48", "#9333EA",
    "#4F46E5", "#0891B2"
)

private val WEEKDAY_LABELS = listOf("周日", "周一", "周二", "周三", "周四", "周五", "周六")

fun weekdayLabel(dayOfWeek: Int): String = WEEKDAY_LABELS[dayOfWeek.coerceIn(0, 6)]

/**
 * 剥离历史 #80XXXXXX 半透明前缀，提取标准 6 位 #RRGGBB 供深浅双色主题精准配色。
 */
fun extractCourseRgb(rawHex: String): String {
    val clean = rawHex.trim().removePrefix("#").uppercase()
    val rgb = when (clean.length) {
        8 -> clean.substring(2)
        6 -> clean
        else -> "2563EB"
    }
    return "#$rgb"
}

/**
 * 解析同济大学常见周次字符串（如 "1-16周"、"1-15单周"、"2-16双周"、"1,3,5-8周"）。
 */
fun parseWeekExpression(expr: String, maxWeek: Int = 20): List<Int> {
    if (expr.isBlank()) return emptyList()
    val normalized = expr
        .replace("，", ",")
        .replace("、", ",")
        .replace("至", "-")
        .replace("~", "-")
        .replace("～", "-")
    val out = linkedSetOf<Int>()
    val parts = normalized.split(",")
    for (rawPart in parts) {
        val part = rawPart.trim()
        if (part.isEmpty()) continue
        val isOdd = part.contains("单")
        val isEven = part.contains("双")
        val rangeMatch = Regex("(\\d+)\\s*-\\s*(\\d+)").find(part)
        if (rangeMatch != null) {
            val s = rangeMatch.groupValues[1].toInt().coerceIn(1, maxWeek)
            val e = rangeMatch.groupValues[2].toInt().coerceIn(1, maxWeek)
            for (w in minOf(s, e)..maxOf(s, e)) {
                if (isOdd && w % 2 == 0) continue
                if (isEven && w % 2 != 0) continue
                out.add(w)
            }
        } else {
            Regex("\\d+").findAll(part).forEach { m ->
                val w = m.value.toIntOrNull()
                if (w != null && w in 1..maxWeek) {
                    if (isOdd && w % 2 == 0) return@forEach
                    if (isEven && w % 2 != 0) return@forEach
                    out.add(w)
                }
            }
        }
    }
    return out.sorted()
}

/**
 * 智能压缩周数区间展示（如 "1-16 周"、"1-15 单周"、"2-16 双周"、"1-3、5-6、10 周"）。
 */
fun formatWeekRanges(weeks: List<Int>): String {
    val sorted = weeks.filter { it in 1..30 }.distinct().sorted()
    if (sorted.isEmpty()) return "未设置周数"
    if (sorted.size == 1) return "第 ${sorted[0]} 周"

    if (sorted.size >= 3) {
        val allOdd = sorted.all { it % 2 == 1 }
        val allEven = sorted.all { it % 2 == 0 }
        var step2 = true
        for (i in 1 until sorted.size) {
            if (sorted[i] - sorted[i - 1] != 2) {
                step2 = false
                break
            }
        }
        if (step2 && allOdd) return "${sorted.first()}-${sorted.last()} 单周"
        if (step2 && allEven) return "${sorted.first()}-${sorted.last()} 双周"
    }

    val segments = mutableListOf<String>()
    var segStart = sorted[0]
    var segPrev = sorted[0]
    for (i in 1 until sorted.size) {
        val cur = sorted[i]
        if (cur == segPrev + 1) {
            segPrev = cur
        } else {
            segments.add(if (segStart == segPrev) "$segStart" else "$segStart-$segPrev")
            segStart = cur
            segPrev = cur
        }
    }
    segments.add(if (segStart == segPrev) "$segStart" else "$segStart-$segPrev")
    return "${segments.joinToString("、")} 周"
}

/**
 * 构建「课表总览」分组列表，按课程名归并多时段排课，并按「本周有课 → 即将开课 → 已结课」排序。
 */
fun buildSemesterCourseOverview(
    courses: List<CourseItem>,
    currentWeek: Int
): List<CourseOverviewGroup> {
    val grouped = linkedMapOf<String, MutableList<CourseItem>>()
    for (c in courses) {
        val key = c.name.trim().ifEmpty { "未命名课程" }
        grouped.getOrPut(key) { mutableListOf() }.add(c)
    }

    val groups = grouped.map { (name, list) ->
        val allWeeks = list.flatMap { it.weekOfTerm }.distinct().sorted()
        val first = list.first()
        val firstWeek = allWeeks.firstOrNull() ?: 1
        val lastWeek = allWeeks.lastOrNull() ?: 1
        val hasThisWeek = currentWeek > 0 && allWeeks.contains(currentWeek)
        val status = when {
            currentWeek <= 0 -> "upcoming"
            currentWeek < firstWeek -> "upcoming"
            currentWeek > lastWeek -> "finished"
            else -> "active"
        }
        val slots = list.sortedWith(compareBy<CourseItem> { if (it.dayOfWeek == 0) 7 else it.dayOfWeek }.thenBy { it.timeSpan.minOrNull() ?: 1 })
            .map { c ->
                val sortedPeriods = c.timeSpan.map { clampPeriodIndex(it) }.distinct().sorted()
                val pLabel = if (sortedPeriods.size >= 2) {
                    "第 ${sortedPeriods.first()}-${sortedPeriods.last()} 节"
                } else if (sortedPeriods.size == 1) {
                    "第 ${sortedPeriods[0]} 节"
                } else {
                    "未设节次"
                }
                CourseOverviewSlot(
                    courseId = c.id,
                    dayOfWeek = c.dayOfWeek,
                    dayLabel = weekdayLabel(c.dayOfWeek),
                    periodsLabel = pLabel,
                    timeRange = periodTimeRange(sortedPeriods),
                    location = c.location.ifBlank { "地点待定" },
                    weeksText = formatWeekRanges(c.weekOfTerm),
                    weekCount = c.weekOfTerm.distinct().size,
                    firstWeek = c.weekOfTerm.minOrNull() ?: 1
                )
            }

        CourseOverviewGroup(
            name = name,
            teacher = list.map { it.teacher }.firstOrNull { it.isNotBlank() } ?: "",
            credits = list.map { it.credits }.firstOrNull { it.isNotBlank() } ?: "",
            colorHex = extractCourseRgb(first.colorHex),
            allWeeks = allWeeks,
            weeksSummary = formatWeekRanges(allWeeks),
            weekCount = allWeeks.size,
            status = status,
            hasClassThisWeek = hasThisWeek,
            firstWeek = firstWeek,
            slots = slots
        )
    }

    return groups.sortedWith(
        compareBy<CourseOverviewGroup>(
            { if (it.hasClassThisWeek) 0 else if (it.status == "active") 1 else if (it.status == "upcoming") 2 else 3 },
            { it.firstWeek },
            { it.name }
        )
    )
}
