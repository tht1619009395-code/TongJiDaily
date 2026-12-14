package com.tongji.daily.core

import java.util.Calendar

/**
 * 同济大学嘉定校区出行班车/公交实时倒计时引擎（与鸿蒙版 TongjiBusSchedule.ets 100% 同步）。
 */
data class BusLineSchedule(
    val id: String,
    val name: String,
    val metroLine: String,
    val fare: String,
    val accentHex: String,
    val fromCampusStop: String,
    val toCampusStop: String,
    val weekdayFromCampus: List<String>,
    val weekdayToCampus: List<String>,
    val weekendFromCampus: List<String>,
    val weekendToCampus: List<String>
)

data class NextBusDeparture(
    val lineId: String,
    val lineName: String,
    val metroLine: String,
    val fare: String,
    val accentHex: String,
    val boardingStop: String,
    val nextTime: String,
    val minutesLeft: Int,
    val followingTimes: List<String>,
    val endedToday: Boolean
)

val JIADING_BUS_LINES: List<BusLineSchedule> = listOf(
    BusLineSchedule(
        id = "auto_city_shuttle",
        name = "上海汽车城短驳车",
        metroLine = "11号线",
        fare = "免费",
        accentHex = "#0284C7",
        fromCampusStop = "7号楼候车点 / 仰望星空 / 同心楼",
        toCampusStop = "曹安公路安谐路（822路站）",
        weekdayFromCampus = listOf(
            "06:25", "06:40", "06:55", "07:10", "07:30", "07:50", "08:20", "08:55", "09:30",
            "10:10", "10:45", "11:45", "12:20", "12:55", "13:30", "14:05", "14:40", "15:15",
            "16:00", "16:40", "17:35", "18:15", "18:45", "19:15", "19:45", "20:15", "20:45",
            "21:15", "21:45"
        ),
        weekdayToCampus = listOf(
            "06:40", "06:55", "07:10", "07:25", "07:45", "08:05", "08:35", "09:10", "09:45",
            "10:25", "11:00", "12:00", "12:35", "13:10", "13:45", "14:20", "14:55", "15:30",
            "16:15", "16:55", "17:50", "18:30", "19:00", "19:30", "20:00", "20:30", "21:00",
            "21:30", "22:20"
        ),
        weekendFromCampus = listOf(
            "06:40", "06:55", "07:30", "07:50", "08:20", "08:55", "09:30", "10:10", "10:45",
            "11:45", "12:20", "13:30", "14:05", "14:40", "16:40", "18:15", "18:45", "19:15",
            "19:45", "20:15", "20:45", "21:15", "21:45"
        ),
        weekendToCampus = listOf(
            "06:55", "07:10", "07:45", "08:35", "09:10", "09:45", "10:25", "11:00", "12:00",
            "12:35", "13:45", "14:20", "14:55", "16:55", "18:30", "19:00", "19:30", "20:00",
            "20:30", "21:00", "21:30", "22:20"
        )
    ),
    BusLineSchedule(
        id = "jiading_112",
        name = "嘉定 112 路",
        metroLine = "11号线",
        fare = "2元",
        accentHex = "#0B4EA2",
        fromCampusStop = "绿苑路曹安公路",
        toCampusStop = "曹安公路安谐路 / 安亭地铁站",
        weekdayFromCampus = listOf(
            "06:52", "07:17", "07:47", "08:22", "09:02", "09:32", "09:57", "10:27", "11:12",
            "11:57", "12:42", "13:27", "14:17", "15:07", "15:57", "16:37", "17:22", "17:52",
            "18:32", "19:12", "19:47", "20:22"
        ),
        weekdayToCampus = listOf(
            "05:47", "06:12", "06:37", "07:07", "07:37", "08:07", "08:37", "09:17", "10:02",
            "10:47", "11:32", "12:17", "13:07", "13:57", "14:47", "15:27", "16:07", "16:37",
            "17:17", "17:57", "18:37", "19:17"
        ),
        weekendFromCampus = listOf(
            "06:52", "07:42", "08:32", "09:12", "09:57", "10:42", "11:27", "12:12", "12:57",
            "13:42", "14:32", "15:22", "16:12", "17:02", "17:52", "18:32", "19:07", "19:42",
            "20:22"
        ),
        weekendToCampus = listOf(
            "05:47", "06:37", "07:27", "08:07", "08:47", "09:32", "10:17", "11:02", "11:47",
            "12:27", "13:17", "14:07", "14:57", "15:47", "16:37", "17:17", "17:52", "18:37",
            "19:17"
        )
    ),
    BusLineSchedule(
        id = "jiading_132",
        name = "嘉定 132 路",
        metroLine = "11号线",
        fare = "2元",
        accentHex = "#0D9488",
        fromCampusStop = "昌吉东路绿苑路（北门斜对面）",
        toCampusStop = "公交昌吉东路站（大桥正下方）",
        weekdayFromCampus = listOf(
            "07:03", "07:30", "07:56", "08:16", "08:36", "08:56", "09:21", "09:41", "09:56",
            "10:16", "10:36", "10:56", "11:21", "11:46", "12:11", "12:36", "13:01", "13:26",
            "13:56", "14:26", "14:56", "15:26", "15:56", "16:26", "16:46", "17:06", "17:26",
            "17:51", "18:11", "18:36", "19:01", "19:28", "19:48", "20:08", "20:23"
        ),
        weekdayToCampus = listOf(
            "06:00", "06:20", "06:40", "07:00", "07:15", "07:35", "08:00", "08:25", "08:45",
            "09:05", "09:25", "09:50", "10:15", "10:40", "11:05", "11:30", "11:55", "12:20",
            "12:50", "13:20", "13:50", "14:20", "14:50", "15:20", "15:50", "16:00", "16:20",
            "16:40", "17:00", "17:25", "17:50", "18:15", "18:40", "19:00", "19:20"
        ),
        weekendFromCampus = listOf(
            "07:03", "07:41", "08:16", "08:46", "09:16", "09:41", "10:06", "10:31", "10:56",
            "11:26", "11:56", "12:26", "12:56", "13:26", "13:56", "14:26", "14:56", "15:26",
            "15:56", "16:26", "16:56", "17:26", "17:56", "18:26", "18:56", "19:23", "19:53",
            "20:23"
        ),
        weekendToCampus = listOf(
            "06:00", "06:35", "07:10", "07:40", "08:05", "08:30", "08:55", "09:20", "09:45",
            "10:15", "10:45", "11:15", "11:45", "12:15", "12:45", "13:15", "13:45", "14:15",
            "14:45", "15:15", "15:45", "16:15", "16:45", "17:15", "17:45", "18:15", "18:50",
            "19:20"
        )
    ),
    BusLineSchedule(
        id = "jiading_dz1",
        name = "嘉定 DZ1（封浜短驳）",
        metroLine = "14号线",
        fare = "2元",
        accentHex = "#7C3AED",
        fromCampusStop = "7号楼候车点 / 仰望星空 / 同心楼",
        toCampusStop = "14号线封浜站5号口后翔封路对面",
        weekdayFromCampus = listOf("06:50", "08:10", "09:50", "16:10", "17:35", "19:10"),
        weekdayToCampus = listOf("07:25", "08:45", "10:25", "16:45", "18:10", "19:45"),
        weekendFromCampus = listOf("06:50", "08:10", "09:50", "16:10", "17:35", "19:10"),
        weekendToCampus = listOf("07:25", "08:45", "10:25", "16:45", "18:10", "19:45")
    ),
    BusLineSchedule(
        id = "beian_express",
        name = "北安跨线",
        metroLine = "14号线",
        fare = "2元",
        accentHex = "#6D28D9",
        fromCampusStop = "曹安公路绿苑路（正门不过马路）",
        toCampusStop = "14号线封浜站5号口后翔封路对面",
        weekdayFromCampus = listOf(
            "06:00", "07:00", "08:00", "09:00", "10:10", "11:20", "12:30", "13:30",
            "14:30", "15:30", "16:30", "17:40", "18:50", "19:50", "20:50"
        ),
        weekdayToCampus = listOf(
            "07:10", "08:10", "09:10", "10:10", "11:20", "12:30", "13:40", "14:40",
            "15:40", "16:40", "17:40", "18:50", "20:00", "21:00", "22:00"
        ),
        weekendFromCampus = listOf(
            "06:00", "07:00", "08:00", "09:00", "10:10", "11:20", "12:30", "13:30",
            "14:30", "15:30", "16:30", "17:40", "18:50", "19:50", "20:50"
        ),
        weekendToCampus = listOf(
            "07:10", "08:10", "09:10", "10:10", "11:20", "12:30", "13:40", "14:40",
            "15:40", "16:40", "17:40", "18:50", "20:00", "21:00", "22:00"
        )
    )
)

private fun parseMinutesOfDay(hhmm: String): Int {
    val parts = hhmm.split(":")
    val h = parts.getOrNull(0)?.toIntOrNull() ?: 0
    val m = parts.getOrNull(1)?.toIntOrNull() ?: 0
    return h * 60 + m
}

fun getUpcomingBusDepartures(
    nowMinutes: Int,
    isWeekend: Boolean,
    fromCampus: Boolean,
    metroFilter: String = "全部"
): List<NextBusDeparture> {
    return JIADING_BUS_LINES
        .filter { metroFilter == "全部" || it.metroLine == metroFilter }
        .map { line ->
            val times = when {
                fromCampus && !isWeekend -> line.weekdayFromCampus
                fromCampus && isWeekend -> line.weekendFromCampus
                !fromCampus && !isWeekend -> line.weekdayToCampus
                else -> line.weekendToCampus
            }
            val stop = if (fromCampus) line.fromCampusStop else line.toCampusStop
            val upcoming = times.filter { parseMinutesOfDay(it) >= nowMinutes }
            if (upcoming.isEmpty()) {
                NextBusDeparture(
                    lineId = line.id,
                    lineName = line.name,
                    metroLine = line.metroLine,
                    fare = line.fare,
                    accentHex = line.accentHex,
                    boardingStop = stop,
                    nextTime = "今日已末班",
                    minutesLeft = Int.MAX_VALUE,
                    followingTimes = emptyList(),
                    endedToday = true
                )
            } else {
                val first = upcoming.first()
                NextBusDeparture(
                    lineId = line.id,
                    lineName = line.name,
                    metroLine = line.metroLine,
                    fare = line.fare,
                    accentHex = line.accentHex,
                    boardingStop = stop,
                    nextTime = first,
                    minutesLeft = parseMinutesOfDay(first) - nowMinutes,
                    followingTimes = upcoming.drop(1).take(4),
                    endedToday = false
                )
            }
        }
        .sortedWith(compareBy<NextBusDeparture>({ it.endedToday }, { it.minutesLeft }))
}

fun currentNowMinutesAndWeekend(): Pair<Int, Boolean> {
    val cal = Calendar.getInstance()
    val mins = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
    val dow = cal.get(Calendar.DAY_OF_WEEK)
    val isWeekend = dow == Calendar.SATURDAY || dow == Calendar.SUNDAY
    return mins to isWeekend
}
