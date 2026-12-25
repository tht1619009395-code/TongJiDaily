package com.tongji.daily.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Calendar

class TongjiCoreTest {

    @Test
    fun tongjiCalendarRecognizesWeek14In2026Sem1() {
        val cal = Calendar.getInstance().apply { set(2026, Calendar.DECEMBER, 14, 10, 0, 0) }
        val status = resolveTongjiCalendarWeek(cal.timeInMillis)
        assertTrue(status.inSemester)
        assertEquals("2026-2027学年第一学期", status.semesterName)
        assertEquals(14, status.currentWeek)
        assertFalse(status.isExamWeek)
    }

    @Test
    fun weekParserAndOverviewWorkCorrectly() {
        assertEquals(listOf(1, 3, 5, 7, 9), parseWeekExpression("1-9单周"))
        assertEquals("2-8 双周", formatWeekRanges(listOf(2, 4, 6, 8)))
        assertEquals("1-3、5-6、10 周", formatWeekRanges(listOf(1, 2, 3, 5, 6, 10)))

        val groups = buildSemesterCourseOverview(
            listOf(
                CourseItem(name = "电工学", dayOfWeek = 2, timeSpan = listOf(9, 10, 11), weekOfTerm = (1..16).toList(), credits = "3"),
                CourseItem(name = "理论力学II", dayOfWeek = 1, timeSpan = listOf(1, 2), weekOfTerm = (1..8).toList(), credits = "3.5")
            ),
            currentWeek = 14
        )
        assertEquals(2, groups.size)
        assertEquals("电工学", groups[0].name)
        assertTrue(groups[0].hasClassThisWeek)
        assertEquals("finished", groups[1].status)
    }

    @Test
    fun canvasProtocolNormalizesCookieAndValidatesQr() {
        val raw = "Cookie: _canvas_middle_session=abc%252Bdef%252Fghi%253D; other=1"
        assertEquals("_canvas_middle_session=abc%2Bdef%2Fghi%3D", normalizeCanvasCookie(raw))

        assertTrue(validateCanvasQrUrl("https://canvas.tongji.edu.cn/lms/mobile/forscan?courseCode=115674&rollCallToken=ba645e5a769344d8b82e3bb2b15f1972_NORMAL_5ab8ed42d2a31da0edc4b9fe87f3f942"))
        assertTrue(validateCanvasQrUrl("https://courses.tongji.edu.cn/forscan/rollcall?id=123"))
        assertFalse(validateCanvasQrUrl("https://evil.example.com/forscan/rollcall"))

        val (st, _) = parseSignInResponse(200, null, "<html>签到成功</html>")
        assertEquals(CanvasSignStatus.SUCCESS, st)

        val (iamSt, _) = parseSignInResponse(200, null, "<html><title>同济大学统一身份认证</title><script>var msg='会话已失效';</script></html>")
        assertEquals(CanvasSignStatus.CREDENTIAL_EXPIRED, iamSt)

        val (empty404St, empty404Detail) = parseSignInResponse(404, null, "{}")
        assertEquals(CanvasSignStatus.FAILED, empty404St)
        assertTrue(empty404Detail.contains("404"))

        val imported = parseBatchTjImportText(
            """{"users":[{"displayName":"测试同学","accessToken":"_canvas_middle_session=xyz123"}]}"""
        )
        assertEquals(1, imported.size)
        assertEquals("测试同学", imported[0].displayName)
    }

    @Test
    fun gpaAndBusAndDeviceHelpersWorkAccurately() {
        val summary = calculateTongjiGpa(
            listOf(
                GpaCourseEntry(name = "高等数学", credits = 5.0, grade = TongjiGradeLevel.EXCELLENT),
                GpaCourseEntry(name = "大学物理", credits = 5.0, grade = TongjiGradeLevel.GOOD)
            )
        )
        assertEquals(4.5, summary.weightedGpa5, 0.001)
        assertEquals(4.5, requiredFutureGpa(10.0, 4.5, 10.0, 4.5)!!, 0.001)

        val buses = getUpcomingBusDepartures(nowMinutes = 8 * 60 + 10, isWeekend = false, fromCampus = true, metroFilter = "11号线")
        assertTrue(buses.isNotEmpty())
        assertFalse(buses.first().endedToday)

        assertEquals("高通骁龙 8 至尊版 (Snapdragon 8 Elite)", normalizeAndroidSocName("SM8750", ""))
        assertEquals(16, snapRamTierGbFromBytes(15L * 1024 * 1024 * 1024))
        assertEquals("512 GB", snapStorageTierLabelFromBytes(470L * 1_000_000_000))
    }

    @Test
    fun tongjiScheduleAndExamParserHandlesRealFormats() {
        assertEquals("2026-12-29 13:30~15:30", formatExamRangeString("2026-12-29 第16周 星期二 13:30-15:30"))
        val range = parseExamRangeMillis("2026-12-29 第16周 星期二 13:30-15:30")
        assertTrue(range != null && range.second > range.first)

        val courseJson = org.json.JSONArray(
            """[{"courseName":"大学物理","teacherName":"王老师","roomName":"博楼B213","dayOfWeek":2,"timeStart":3,"timeEnd":4,"weeksText":"1-16周","credits":"4"}]"""
        )
        val courses = parseTongjiTimetableArray(courseJson)
        assertEquals(1, courses.size)
        assertEquals("大学物理", courses[0].name)
        assertEquals(listOf(3, 4), courses[0].timeSpan)
        assertEquals(16, courses[0].weekOfTerm.size)

        val examJson = org.json.JSONArray(
            """[{"courseName":"高等数学","examDate":"2026-12-29 第16周 星期二 08:00-10:00","roomName":"广楼G204","seatNo":"12"}]"""
        )
        val exams = parseTongjiExamArray(examJson)
        assertEquals(1, exams.size)
        assertEquals("高等数学", exams[0].subject)
        assertEquals("2026-12-29 08:00~10:00", exams[0].startTimeText)
        assertTrue(exams[0].location.contains("座12"))
    }
}
