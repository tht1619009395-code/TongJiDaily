package com.tongji.daily.core

import java.util.Calendar
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * 同济大学现行 11 节次作息时间表（45 分钟/节，小课间 5 分钟，大课间 25 分钟，晚课 18:30 起）
 * 与鸿蒙版 ScheduleSources.ets 100% 同步。
 */
data class PeriodSlot(
    val period: Int,
    val start: String,
    val end: String,
    val section: String
)

val TONGJI_BELL_SCHEDULE: List<PeriodSlot> = listOf(
    PeriodSlot(1, "08:00", "08:45", "上午"),
    PeriodSlot(2, "08:50", "09:35", "上午"),
    PeriodSlot(3, "10:00", "10:45", "上午"),
    PeriodSlot(4, "10:50", "11:35", "上午"),
    PeriodSlot(5, "13:30", "14:15", "下午"),
    PeriodSlot(6, "14:20", "15:05", "下午"),
    PeriodSlot(7, "15:30", "16:15", "下午"),
    PeriodSlot(8, "16:20", "17:05", "下午"),
    PeriodSlot(9, "18:30", "19:15", "晚上"),
    PeriodSlot(10, "19:20", "20:05", "晚上"),
    PeriodSlot(11, "20:10", "20:55", "晚上")
)

const val PERIOD_COUNT = 11

fun clampPeriodIndex(p: Int): Int = p.coerceIn(1, PERIOD_COUNT)

fun periodTimeRange(periods: List<Int>): String {
    if (periods.isEmpty()) return "--"
    val sorted = periods.map { clampPeriodIndex(it) }.sorted()
    val first = TONGJI_BELL_SCHEDULE[sorted.first() - 1]
    val last = TONGJI_BELL_SCHEDULE[sorted.last() - 1]
    return "${first.start}-${last.end}"
}

/**
 * 同济大学多学年官方校历与自动教学周次识别引擎（与鸿蒙版 TongjiCalendar.ets 1:1 同步）。
 */
data class TongjiSemesterCalendar(
    val name: String,
    val startYear: Int,
    val startMonth: Int,
    val startDay: Int,
    val teachingWeeks: Int = 16,
    val totalWeeks: Int = 18
)

data class TongjiCalendarStatus(
    val inSemester: Boolean,
    val semesterName: String,
    val currentWeek: Int,
    val totalWeeks: Int,
    val teachingWeeks: Int,
    val isExamWeek: Boolean,
    val vacationName: String,
    val daysRemaining: Int,
    val progressPercent: Int,
    val sundayBeginTimeMs: Long,
    val shortLabel: String,
    val detailLabel: String
)

private const val DAY_MS = 24L * 60L * 60L * 1000L

val TONGJI_SEMESTERS: List<TongjiSemesterCalendar> = listOf(
    TongjiSemesterCalendar("2024-2025学年第一学期", 2024, 9, 9),
    TongjiSemesterCalendar("2024-2025学年第二学期", 2025, 2, 24),
    TongjiSemesterCalendar("2025-2026学年第一学期", 2025, 9, 15),
    TongjiSemesterCalendar("2025-2026学年第二学期", 2026, 3, 2),
    TongjiSemesterCalendar("2026-2027学年第一学期", 2026, 9, 14),
    TongjiSemesterCalendar("2026-2027学年第二学期", 2027, 2, 22),
    TongjiSemesterCalendar("2027-2028学年第一学期", 2027, 9, 13),
    TongjiSemesterCalendar("2027-2028学年第二学期", 2028, 2, 21)
)

private fun localDateStartMs(year: Int, month1Based: Int, day: Int): Long {
    val cal = Calendar.getInstance()
    cal.set(year, month1Based - 1, day, 0, 0, 0)
    cal.set(Calendar.MILLISECOND, 0)
    return cal.timeInMillis
}

private fun normalizeToLocalMidnight(ms: Long): Long {
    val cal = Calendar.getInstance()
    cal.timeInMillis = ms
    cal.set(Calendar.HOUR_OF_DAY, 0)
    cal.set(Calendar.MINUTE, 0)
    cal.set(Calendar.SECOND, 0)
    cal.set(Calendar.MILLISECOND, 0)
    return cal.timeInMillis
}

fun resolveTongjiCalendarWeek(nowMs: Long = System.currentTimeMillis()): TongjiCalendarStatus {
    val todayMs = normalizeToLocalMidnight(nowMs)
    val todayCal = Calendar.getInstance().apply { timeInMillis = todayMs }
    val todayMonth = todayCal.get(Calendar.MONTH) + 1

    for (sem in TONGJI_SEMESTERS) {
        val startMonMs = localDateStartMs(sem.startYear, sem.startMonth, sem.startDay)
        val diffDays = ((todayMs - startMonMs).toDouble() / DAY_MS).roundToInt()
        val totalDays = sem.totalWeeks * 7
        if (diffDays in 0 until totalDays) {
            val week = floor(diffDays / 7.0).toInt() + 1
            val isExam = week > sem.teachingWeeks
            val officialEndDiff = totalDays - 3
            val daysLeft = max(0, officialEndDiff - diffDays)
            val pct = ((week.toDouble() / sem.totalWeeks) * 100.0).roundToInt().coerceIn(1, 100)
            val shortLabel = if (isExam) "第 $week 周 · 考试周" else "第 $week 周"
            val detailLabel = if (isExam) {
                "${sem.name} · 第 $week/${sem.totalWeeks} 周（期末考试周）"
            } else {
                "${sem.name} · 第 $week/${sem.totalWeeks} 周 · 距放假约 $daysLeft 天"
            }
            return TongjiCalendarStatus(
                inSemester = true,
                semesterName = sem.name,
                currentWeek = week,
                totalWeeks = sem.totalWeeks,
                teachingWeeks = sem.teachingWeeks,
                isExamWeek = isExam,
                vacationName = "",
                daysRemaining = daysLeft,
                progressPercent = pct,
                sundayBeginTimeMs = startMonMs - DAY_MS,
                shortLabel = shortLabel,
                detailLabel = detailLabel
            )
        }
    }

    var nextSem: TongjiSemesterCalendar? = null
    var daysUntilNext = Int.MAX_VALUE
    for (sem in TONGJI_SEMESTERS) {
        val startMonMs = localDateStartMs(sem.startYear, sem.startMonth, sem.startDay)
        val diffDays = ((startMonMs - todayMs).toDouble() / DAY_MS).roundToInt()
        if (diffDays > 0 && diffDays < daysUntilNext) {
            daysUntilNext = diffDays
            nextSem = sem
        }
    }

    val vacName = if (todayMonth in 1..3) "寒假" else "暑假"
    val fallback = nextSem ?: TONGJI_SEMESTERS.last()
    val startMonMs = localDateStartMs(fallback.startYear, fallback.startMonth, fallback.startDay)
    val left = if (daysUntilNext == Int.MAX_VALUE) 0 else daysUntilNext
    val detail = if (left > 0) {
        "${vacName}中 · 距 ${fallback.name} 开学还有 $left 天"
    } else {
        "${vacName}中"
    }

    return TongjiCalendarStatus(
        inSemester = false,
        semesterName = fallback.name,
        currentWeek = 0,
        totalWeeks = fallback.totalWeeks,
        teachingWeeks = fallback.teachingWeeks,
        isExamWeek = false,
        vacationName = vacName,
        daysRemaining = left,
        progressPercent = 0,
        sundayBeginTimeMs = startMonMs - DAY_MS,
        shortLabel = "${vacName}中",
        detailLabel = detail
    )
}
