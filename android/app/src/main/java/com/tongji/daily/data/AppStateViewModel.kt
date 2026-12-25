package com.tongji.daily.data

import android.app.Application
import android.content.ContentValues
import android.provider.CalendarContract
import androidx.lifecycle.AndroidViewModel
import com.tongji.daily.BuildConfig
import com.tongji.daily.core.CanvasAccount
import com.tongji.daily.core.CanvasHistoryRecord
import com.tongji.daily.core.CourseItem
import com.tongji.daily.core.ExamItem
import com.tongji.daily.core.GpaCourseEntry
import com.tongji.daily.core.TONGJI_BELL_SCHEDULE
import com.tongji.daily.core.TodoItem
import com.tongji.daily.core.TongjiCalendarStatus
import com.tongji.daily.core.TongjiGradeLevel
import com.tongji.daily.core.clampPeriodIndex
import com.tongji.daily.core.parseBatchTjImportText
import com.tongji.daily.core.parseExamRangeMillis
import com.tongji.daily.core.resolveTongjiCalendarWeek
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import java.io.InputStream
import java.io.OutputStream
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone

class AppStateViewModel(application: Application) : AndroidViewModel(application) {
    private val store = AppStore(application.applicationContext)

    private val _settings = MutableStateFlow(store.loadSettings())
    val settings: StateFlow<AppSettings> = _settings.asStateFlow()

    private val _studentId = MutableStateFlow(store.loadStudentId())
    val studentId: StateFlow<String> = _studentId.asStateFlow()

    private val _courses = MutableStateFlow(store.loadCourses())
    val courses: StateFlow<List<CourseItem>> = _courses.asStateFlow()

    private val _exams = MutableStateFlow(store.loadExams())
    val exams: StateFlow<List<ExamItem>> = _exams.asStateFlow()

    private val _todos = MutableStateFlow(store.loadTodos())
    val todos: StateFlow<List<TodoItem>> = _todos.asStateFlow()

    private val _canvasAccounts = MutableStateFlow(store.loadCanvasAccounts())
    val canvasAccounts: StateFlow<List<CanvasAccount>> = _canvasAccounts.asStateFlow()

    private val _canvasHistory = MutableStateFlow(store.loadCanvasHistory())
    val canvasHistory: StateFlow<List<CanvasHistoryRecord>> = _canvasHistory.asStateFlow()

    private val _gpaCourses = MutableStateFlow(store.loadGpaCourses())
    val gpaCourses: StateFlow<List<GpaCourseEntry>> = _gpaCourses.asStateFlow()

    private val _calendarStatus = MutableStateFlow(resolveTongjiCalendarWeek())
    val calendarStatus: StateFlow<TongjiCalendarStatus> = _calendarStatus.asStateFlow()

    private fun todayDateKey(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    private val _focusStats = MutableStateFlow(store.loadFocusStats(todayDateKey()))
    val focusStats: StateFlow<FocusStats> = _focusStats.asStateFlow()

    fun hasUnseenUpdate(): Boolean = _settings.value.lastSeenVersion != BuildConfig.VERSION_NAME

    fun markCurrentVersionSeen() {
        updateSettings { it.copy(lastSeenVersion = BuildConfig.VERSION_NAME) }
    }

    fun recordFocusSession(minutes: Int) {
        val key = todayDateKey()
        val cur = store.loadFocusStats(key)
        val next = cur.copy(
            dateKey = key,
            todayMinutes = cur.todayMinutes + minutes,
            todaySessions = cur.todaySessions + 1,
            totalMinutes = cur.totalMinutes + minutes,
            totalSessions = cur.totalSessions + 1
        )
        _focusStats.value = next
        store.saveFocusStats(next)
    }

    fun refreshCalendarStatus() {
        _calendarStatus.value = resolveTongjiCalendarWeek()
    }

    fun updateSettings(transform: (AppSettings) -> AppSettings) {
        val next = transform(_settings.value)
        _settings.value = next
        store.saveSettings(next)
    }

    fun saveUnifiedAuth(uid: String, password: String) {
        store.saveUnifiedAuth(uid, password)
        _studentId.value = uid.trim()
    }

    fun loadUnifiedPassword(): String = store.loadStudentPassword()

    fun clearUnifiedAuth() {
        store.clearUnifiedAuth()
        _studentId.value = ""
    }

    // === 课程 CRUD ===
    fun upsertCourse(course: CourseItem) {
        val current = _courses.value.toMutableList()
        val idx = current.indexOfFirst { it.id == course.id }
        if (idx >= 0) current[idx] = course else current.add(course)
        _courses.value = current
        store.saveCourses(current)
    }

    fun replaceCourses(list: List<CourseItem>) {
        _courses.value = list
        store.saveCourses(list)
    }

    fun deleteCourse(id: String) {
        val next = _courses.value.filterNot { it.id == id }
        _courses.value = next
        store.saveCourses(next)
    }

    // === 考试 CRUD ===
    fun upsertExam(exam: ExamItem) {
        val current = _exams.value.toMutableList()
        val idx = current.indexOfFirst { it.id == exam.id }
        if (idx >= 0) current[idx] = exam else current.add(exam)
        _exams.value = current
        store.saveExams(current)
    }

    fun deleteExam(id: String) {
        val next = _exams.value.filterNot { it.id == id }
        _exams.value = next
        store.saveExams(next)
    }

    fun replaceExams(list: List<ExamItem>) {
        _exams.value = list
        store.saveExams(list)
    }

    fun clearExams() {
        _exams.value = emptyList()
        store.saveExams(emptyList())
    }

    // === 待办 CRUD ===
    fun upsertTodo(item: TodoItem) {
        val current = _todos.value.toMutableList()
        val idx = current.indexOfFirst { it.id == item.id }
        if (idx >= 0) current[idx] = item else current.add(0, item)
        _todos.value = current
        store.saveTodos(current)
    }

    fun toggleTodo(id: String) {
        val next = _todos.value.map { if (it.id == id) it.copy(completed = !it.completed) else it }
        _todos.value = next
        store.saveTodos(next)
    }

    fun deleteTodo(id: String) {
        val next = _todos.value.filterNot { it.id == id }
        _todos.value = next
        store.saveTodos(next)
    }

    fun mergeImportedTodos(incoming: List<TodoItem>): Int {
        val existingKeys = _todos.value.map { "${it.title.trim()}|${it.dueText.trim()}" }.toMutableSet()
        val toAdd = mutableListOf<TodoItem>()
        for (item in incoming) {
            val k = "${item.title.trim()}|${item.dueText.trim()}"
            if (existingKeys.add(k)) {
                toAdd.add(item)
            }
        }
        if (toAdd.isNotEmpty()) {
            val next = toAdd + _todos.value
            _todos.value = next
            store.saveTodos(next)
        }
        return toAdd.size
    }

    // === Canvas 账号管理 ===
    fun upsertCanvasAccount(account: CanvasAccount) {
        val current = _canvasAccounts.value.toMutableList()
        val idx = current.indexOfFirst { it.id == account.id || it.accessToken == account.accessToken }
        if (idx >= 0) current[idx] = account else current.add(account)
        val sorted = current.sortedByDescending { it.pinned }
        _canvasAccounts.value = sorted
        store.saveCanvasAccounts(sorted)
    }

    fun importBatchTjFromText(rawText: String): Int {
        val parsed = parseBatchTjImportText(rawText)
        if (parsed.isEmpty()) return 0
        val existingTokens = _canvasAccounts.value.map { it.accessToken }.toMutableSet()
        val added = mutableListOf<CanvasAccount>()
        for (a in parsed) {
            if (existingTokens.add(a.accessToken)) {
                added.add(a)
            }
        }
        if (added.isNotEmpty()) {
            val next = (_canvasAccounts.value + added).sortedByDescending { it.pinned }
            _canvasAccounts.value = next
            store.saveCanvasAccounts(next)
        }
        return added.size
    }

    fun toggleCanvasAccountSelected(id: String) {
        val next = _canvasAccounts.value.map { if (it.id == id) it.copy(selected = !it.selected) else it }
        _canvasAccounts.value = next
        store.saveCanvasAccounts(next)
    }

    fun setAllCanvasSelected(selected: Boolean) {
        val next = _canvasAccounts.value.map { it.copy(selected = selected) }
        _canvasAccounts.value = next
        store.saveCanvasAccounts(next)
    }

    fun toggleCanvasAccountPinned(id: String) {
        val next = _canvasAccounts.value
            .map { if (it.id == id) it.copy(pinned = !it.pinned) else it }
            .sortedByDescending { it.pinned }
        _canvasAccounts.value = next
        store.saveCanvasAccounts(next)
    }

    fun deleteCanvasAccount(id: String) {
        val next = _canvasAccounts.value.filterNot { it.id == id }
        _canvasAccounts.value = next
        store.saveCanvasAccounts(next)
    }

    fun addCanvasHistory(record: CanvasHistoryRecord) {
        val next = (listOf(record) + _canvasHistory.value).take(50)
        _canvasHistory.value = next
        store.saveCanvasHistory(next)
    }

    fun clearCanvasHistory() {
        _canvasHistory.value = emptyList()
        store.saveCanvasHistory(emptyList())
    }

    // === 绩点计算器 ===
    fun upsertGpaCourse(entry: GpaCourseEntry) {
        val current = _gpaCourses.value.toMutableList()
        val idx = current.indexOfFirst { it.id == entry.id }
        if (idx >= 0) current[idx] = entry else current.add(entry)
        _gpaCourses.value = current
        store.saveGpaCourses(current)
    }

    fun deleteGpaCourse(id: String) {
        val next = _gpaCourses.value.filterNot { it.id == id }
        _gpaCourses.value = next
        store.saveGpaCourses(next)
    }

    fun importGpaFromLocalSchedule(): Int {
        val coursesList = _courses.value
        if (coursesList.isEmpty()) return 0
        val existing = _gpaCourses.value.map { it.name }.toMutableSet()
        val added = mutableListOf<GpaCourseEntry>()
        for (c in coursesList) {
            if (existing.add(c.name)) {
                val cr = c.credits.toDoubleOrNull()?.takeIf { it > 0 } ?: 2.0
                added.add(GpaCourseEntry(name = c.name, credits = cr, grade = TongjiGradeLevel.EXCELLENT))
            }
        }
        if (added.isNotEmpty()) {
            val next = _gpaCourses.value + added
            _gpaCourses.value = next
            store.saveGpaCourses(next)
        }
        return added.size
    }

    // === ZIP 备份与恢复 ===
    fun exportZip(out: OutputStream) = store.exportZipBackup(out)

    fun importZip(input: InputStream): Int {
        val n = store.importZipBackup(input)
        _courses.value = store.loadCourses()
        _exams.value = store.loadExams()
        _todos.value = store.loadTodos()
        _gpaCourses.value = store.loadGpaCourses()
        return n
    }

    // === Android 系统日历写入上课日程（需先授予 WRITE_CALENDAR） ===
    fun syncCoursesToSystemCalendar(): Int {
        val ctx = getApplication<Application>()
        val cr = ctx.contentResolver
        val calId = findPrimaryCalendarId() ?: return -1
        val sem = _calendarStatus.value
        val tz = TimeZone.getDefault().id
        var inserted = 0

        for (c in _courses.value) {
            val sortedPeriods = c.timeSpan.map { clampPeriodIndex(it) }.sorted()
            if (sortedPeriods.isEmpty()) continue
            val startSlot = TONGJI_BELL_SCHEDULE[sortedPeriods.first() - 1].start.split(":")
            val endSlot = TONGJI_BELL_SCHEDULE[sortedPeriods.last() - 1].end.split(":")
            val sh = startSlot[0].toInt()
            val sm = startSlot[1].toInt()
            val eh = endSlot[0].toInt()
            val em = endSlot[1].toInt()

            for (w in c.weekOfTerm) {
                val baseDayMs = sem.sundayBeginTimeMs + ((w - 1) * 7L + c.dayOfWeek) * 86_400_000L
                val startCal = Calendar.getInstance().apply {
                    timeInMillis = baseDayMs
                    set(Calendar.HOUR_OF_DAY, sh)
                    set(Calendar.MINUTE, sm)
                    set(Calendar.SECOND, 0)
                }
                val endCal = Calendar.getInstance().apply {
                    timeInMillis = baseDayMs
                    set(Calendar.HOUR_OF_DAY, eh)
                    set(Calendar.MINUTE, em)
                    set(Calendar.SECOND, 0)
                }
                val values = ContentValues().apply {
                    put(CalendarContract.Events.CALENDAR_ID, calId)
                    put(CalendarContract.Events.TITLE, "[同济绳网] ${c.name}")
                    put(CalendarContract.Events.EVENT_LOCATION, c.location)
                    put(CalendarContract.Events.DESCRIPTION, "教师：${c.teacher} · 第 $w 周")
                    put(CalendarContract.Events.DTSTART, startCal.timeInMillis)
                    put(CalendarContract.Events.DTEND, endCal.timeInMillis)
                    put(CalendarContract.Events.EVENT_TIMEZONE, tz)
                }
                runCatching {
                    cr.insert(CalendarContract.Events.CONTENT_URI, values)
                    inserted++
                }
            }
        }
        return inserted
    }

    fun syncExamsToSystemCalendar(): Int {
        val ctx = getApplication<Application>()
        val cr = ctx.contentResolver
        val calId = findPrimaryCalendarId() ?: return -1
        val tz = TimeZone.getDefault().id
        var inserted = 0
        for (ex in _exams.value) {
            val (startMs, endMs) = parseExamRangeMillis(ex.startTimeText) ?: continue
            val values = ContentValues().apply {
                put(CalendarContract.Events.CALENDAR_ID, calId)
                put(CalendarContract.Events.TITLE, "[同济绳网] ${ex.subject}（${ex.type}）")
                put(CalendarContract.Events.EVENT_LOCATION, ex.location)
                put(CalendarContract.Events.DESCRIPTION, "同济绳网考试提醒 · ${ex.startTimeText}")
                put(CalendarContract.Events.DTSTART, startMs)
                put(CalendarContract.Events.DTEND, endMs)
                put(CalendarContract.Events.EVENT_TIMEZONE, tz)
            }
            runCatching {
                cr.insert(CalendarContract.Events.CONTENT_URI, values)
                inserted++
            }
        }
        return inserted
    }

    fun clearTongjiCalendarEvents(): Int {
        val cr = getApplication<Application>().contentResolver
        return runCatching {
            cr.delete(
                CalendarContract.Events.CONTENT_URI,
                "${CalendarContract.Events.TITLE} LIKE ?",
                arrayOf("[同济绳网]%")
            )
        }.getOrDefault(0)
    }

    private fun findPrimaryCalendarId(): Long? {
        val cr = getApplication<Application>().contentResolver
        val projection = arrayOf(CalendarContract.Calendars._ID)
        cr.query(CalendarContract.Calendars.CONTENT_URI, projection, null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) return cursor.getLong(0)
        }
        return null
    }
}
