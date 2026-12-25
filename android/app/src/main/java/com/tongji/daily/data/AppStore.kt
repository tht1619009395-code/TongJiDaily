package com.tongji.daily.data

import android.content.Context
import android.content.SharedPreferences
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey
import com.tongji.daily.core.CanvasAccount
import com.tongji.daily.core.CanvasHistoryRecord
import com.tongji.daily.core.CourseItem
import com.tongji.daily.core.ExamItem
import com.tongji.daily.core.GpaCourseEntry
import com.tongji.daily.core.TodoItem
import com.tongji.daily.core.TongjiGradeLevel
import com.tongji.daily.core.normalizeCanvasCookie
import org.json.JSONArray
import org.json.JSONObject
import java.io.InputStream
import java.io.OutputStream
import java.util.zip.ZipEntry
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream

/**
 * 同济绳网本地数据与安全加密凭据存储（Android Keystore + EncryptedSharedPreferences + ZIP 备份）。
 */
data class AppSettings(
    val nickname: String = "同济人",
    val avatarUri: String = "",
    val lastSeenVersion: String = "",
    val darkMode: Int = 0, // 0=跟随系统, 1=浅色, 2=深色
    val immersionLevel: Int = 1, // 0=弱, 1=均衡, 2=强
    val particleEnabled: Boolean = true,
    val showCanvasCard: Boolean = true,
    val showScheduleCard: Boolean = true,
    val showExamCard: Boolean = true,
    val showTodoCard: Boolean = true,
    val webBackPressHome: Boolean = true
)

data class FocusStats(
    val dateKey: String = "",
    val todayMinutes: Int = 0,
    val todaySessions: Int = 0,
    val totalMinutes: Int = 0,
    val totalSessions: Int = 0
)

class AppStore(context: Context) {
    private val prefs: SharedPreferences =
        context.getSharedPreferences("tongji_daily_store", Context.MODE_PRIVATE)

    private val securePrefs: SharedPreferences = runCatching {
        val key = MasterKey.Builder(context)
            .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
            .build()
        EncryptedSharedPreferences.create(
            context,
            "tongji_daily_secure_vault",
            key,
            EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
            EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM
        )
    }.getOrElse {
        context.getSharedPreferences("tongji_daily_secure_fallback", Context.MODE_PRIVATE)
    }

    // === 基础设置 ===
    fun loadSettings(): AppSettings = AppSettings(
        nickname = prefs.getString("nickname", "同济人") ?: "同济人",
        avatarUri = prefs.getString("avatarUri", "") ?: "",
        lastSeenVersion = prefs.getString("lastSeenVersion", "") ?: "",
        darkMode = prefs.getInt("darkMode", 0),
        immersionLevel = prefs.getInt("immersionLevel", 1),
        particleEnabled = prefs.getBoolean("particleEnabled", true),
        showCanvasCard = prefs.getBoolean("showCanvasCard", true),
        showScheduleCard = prefs.getBoolean("showScheduleCard", true),
        showExamCard = prefs.getBoolean("showExamCard", true),
        showTodoCard = prefs.getBoolean("showTodoCard", true),
        webBackPressHome = prefs.getBoolean("webBackPressHome", true)
    )

    fun saveSettings(s: AppSettings) {
        prefs.edit()
            .putString("nickname", s.nickname)
            .putString("avatarUri", s.avatarUri)
            .putString("lastSeenVersion", s.lastSeenVersion)
            .putInt("darkMode", s.darkMode)
            .putInt("immersionLevel", s.immersionLevel)
            .putBoolean("particleEnabled", s.particleEnabled)
            .putBoolean("showCanvasCard", s.showCanvasCard)
            .putBoolean("showScheduleCard", s.showScheduleCard)
            .putBoolean("showExamCard", s.showExamCard)
            .putBoolean("showTodoCard", s.showTodoCard)
            .putBoolean("webBackPressHome", s.webBackPressHome)
            .apply()
    }

    // === 专注自习统计 ===
    fun loadFocusStats(todayKey: String): FocusStats {
        val savedDate = prefs.getString("focus_date_key", "") ?: ""
        val sameDay = savedDate == todayKey
        return FocusStats(
            dateKey = todayKey,
            todayMinutes = if (sameDay) prefs.getInt("focus_today_min", 0) else 0,
            todaySessions = if (sameDay) prefs.getInt("focus_today_sess", 0) else 0,
            totalMinutes = prefs.getInt("focus_total_min", 0),
            totalSessions = prefs.getInt("focus_total_sess", 0)
        )
    }

    fun saveFocusStats(stats: FocusStats) {
        prefs.edit()
            .putString("focus_date_key", stats.dateKey)
            .putInt("focus_today_min", stats.todayMinutes)
            .putInt("focus_today_sess", stats.todaySessions)
            .putInt("focus_total_min", stats.totalMinutes)
            .putInt("focus_total_sess", stats.totalSessions)
            .apply()
    }

    // === 同济统一身份认证（加密存储） ===
    fun loadStudentId(): String = securePrefs.getString("student_uid", "") ?: ""
    fun loadStudentPassword(): String = securePrefs.getString("student_pwd", "") ?: ""
    fun saveUnifiedAuth(uid: String, pwd: String) {
        securePrefs.edit().putString("student_uid", uid.trim()).putString("student_pwd", pwd).apply()
    }
    fun clearUnifiedAuth() {
        securePrefs.edit().remove("student_uid").remove("student_pwd").apply()
    }

    // === 课程表 ===
    fun loadCourses(): List<CourseItem> {
        val raw = prefs.getString("courses_json", "[]") ?: "[]"
        val out = mutableListOf<CourseItem>()
        runCatching {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                out.add(
                    CourseItem(
                        id = o.optString("id"),
                        name = o.optString("name"),
                        teacher = o.optString("teacher"),
                        location = o.optString("location"),
                        dayOfWeek = o.optInt("dayOfWeek", 1),
                        timeSpan = jsonIntList(o.optJSONArray("timeSpan")),
                        weekOfTerm = jsonIntList(o.optJSONArray("weekOfTerm")),
                        colorHex = o.optString("colorHex", "#2563EB"),
                        priority = o.optInt("priority", 5),
                        credits = o.optString("credits", "")
                    )
                )
            }
        }
        return out
    }

    fun saveCourses(list: List<CourseItem>) {
        val arr = JSONArray()
        for (c in list) {
            arr.put(JSONObject().apply {
                put("id", c.id)
                put("name", c.name)
                put("teacher", c.teacher)
                put("location", c.location)
                put("dayOfWeek", c.dayOfWeek)
                put("timeSpan", JSONArray(c.timeSpan))
                put("weekOfTerm", JSONArray(c.weekOfTerm))
                put("colorHex", c.colorHex)
                put("priority", c.priority)
                put("credits", c.credits)
            })
        }
        prefs.edit().putString("courses_json", arr.toString()).apply()
    }

    // === 考试信息 ===
    fun loadExams(): List<ExamItem> {
        val raw = prefs.getString("exams_json", "[]") ?: "[]"
        val out = mutableListOf<ExamItem>()
        runCatching {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                out.add(
                    ExamItem(
                        id = o.optString("id"),
                        subject = o.optString("subject"),
                        type = o.optString("type", "期末考试"),
                        location = o.optString("location"),
                        startTimeText = o.optString("startTimeText"),
                        note = o.optString("note")
                    )
                )
            }
        }
        return out
    }

    fun saveExams(list: List<ExamItem>) {
        val arr = JSONArray()
        for (e in list) {
            arr.put(JSONObject().apply {
                put("id", e.id)
                put("subject", e.subject)
                put("type", e.type)
                put("location", e.location)
                put("startTimeText", e.startTimeText)
                put("note", e.note)
            })
        }
        prefs.edit().putString("exams_json", arr.toString()).apply()
    }

    // === 待办事项 ===
    fun loadTodos(): List<TodoItem> {
        val raw = prefs.getString("todos_json", "[]") ?: "[]"
        val out = mutableListOf<TodoItem>()
        runCatching {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                out.add(
                    TodoItem(
                        id = o.optString("id"),
                        title = o.optString("title"),
                        detail = o.optString("detail"),
                        courseName = o.optString("courseName"),
                        dueText = o.optString("dueText"),
                        channel = o.optString("channel", "自建"),
                        completed = o.optBoolean("completed", false),
                        priority = o.optInt("priority", 3)
                    )
                )
            }
        }
        return out
    }

    fun saveTodos(list: List<TodoItem>) {
        val arr = JSONArray()
        for (t in list) {
            arr.put(JSONObject().apply {
                put("id", t.id)
                put("title", t.title)
                put("detail", t.detail)
                put("courseName", t.courseName)
                put("dueText", t.dueText)
                put("channel", t.channel)
                put("completed", t.completed)
                put("priority", t.priority)
            })
        }
        prefs.edit().putString("todos_json", arr.toString()).apply()
    }

    // === Canvas 批量签到账号（加密存储） ===
    fun loadCanvasAccounts(): List<CanvasAccount> {
        val raw = securePrefs.getString("canvas_accounts_json", "[]") ?: "[]"
        val out = mutableListOf<CanvasAccount>()
        runCatching {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                val token = normalizeCanvasCookie(o.optString("accessToken"))
                if (token.isNotBlank()) {
                    out.add(
                        CanvasAccount(
                            id = o.optString("id"),
                            displayName = o.optString("displayName"),
                            accessToken = token,
                            selected = o.optBoolean("selected", true),
                            pinned = o.optBoolean("pinned", false),
                            groupName = o.optString("groupName", "默认分组")
                        )
                    )
                }
            }
        }
        return out
    }

    fun saveCanvasAccounts(list: List<CanvasAccount>) {
        val arr = JSONArray()
        for (a in list) {
            arr.put(JSONObject().apply {
                put("id", a.id)
                put("displayName", a.displayName)
                put("accessToken", a.accessToken)
                put("selected", a.selected)
                put("pinned", a.pinned)
                put("groupName", a.groupName)
            })
        }
        securePrefs.edit().putString("canvas_accounts_json", arr.toString()).apply()
    }

    // === Canvas 签到历史 ===
    fun loadCanvasHistory(): List<CanvasHistoryRecord> {
        val raw = prefs.getString("canvas_history_json", "[]") ?: "[]"
        val out = mutableListOf<CanvasHistoryRecord>()
        runCatching {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                out.add(
                    CanvasHistoryRecord(
                        id = o.optString("id"),
                        timestampMs = o.optLong("timestampMs"),
                        qrUrl = o.optString("qrUrl"),
                        successCount = o.optInt("successCount"),
                        totalCount = o.optInt("totalCount"),
                        summary = o.optString("summary")
                    )
                )
            }
        }
        return out
    }

    fun saveCanvasHistory(list: List<CanvasHistoryRecord>) {
        val arr = JSONArray()
        for (h in list.take(50)) {
            arr.put(JSONObject().apply {
                put("id", h.id)
                put("timestampMs", h.timestampMs)
                put("qrUrl", h.qrUrl)
                put("successCount", h.successCount)
                put("totalCount", h.totalCount)
                put("summary", h.summary)
            })
        }
        prefs.edit().putString("canvas_history_json", arr.toString()).apply()
    }

    // === 绩点计算器课程 ===
    fun loadGpaCourses(): List<GpaCourseEntry> {
        val raw = prefs.getString("gpa_courses_json", "[]") ?: "[]"
        val out = mutableListOf<GpaCourseEntry>()
        runCatching {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                val gradeName = o.optString("grade", TongjiGradeLevel.EXCELLENT.name)
                val grade = runCatching { TongjiGradeLevel.valueOf(gradeName) }.getOrDefault(TongjiGradeLevel.EXCELLENT)
                out.add(
                    GpaCourseEntry(
                        id = o.optString("id"),
                        name = o.optString("name"),
                        credits = o.optDouble("credits", 2.0),
                        grade = grade
                    )
                )
            }
        }
        return out
    }

    fun saveGpaCourses(list: List<GpaCourseEntry>) {
        val arr = JSONArray()
        for (g in list) {
            arr.put(JSONObject().apply {
                put("id", g.id)
                put("name", g.name)
                put("credits", g.credits)
                put("grade", g.grade.name)
            })
        }
        prefs.edit().putString("gpa_courses_json", arr.toString()).apply()
    }

    // === ZIP 一键数据备份与恢复 ===
    fun exportZipBackup(out: OutputStream) {
        ZipOutputStream(out).use { zos ->
            writeZipText(zos, "courses.json", prefs.getString("courses_json", "[]") ?: "[]")
            writeZipText(zos, "exams.json", prefs.getString("exams_json", "[]") ?: "[]")
            writeZipText(zos, "todos.json", prefs.getString("todos_json", "[]") ?: "[]")
            writeZipText(zos, "gpa_courses.json", prefs.getString("gpa_courses_json", "[]") ?: "[]")
        }
    }

    fun importZipBackup(input: InputStream): Int {
        var count = 0
        ZipInputStream(input).use { zis ->
            var entry = zis.nextEntry
            while (entry != null) {
                val text = zis.readBytes().toString(Charsets.UTF_8)
                when (entry.name) {
                    "courses.json" -> { prefs.edit().putString("courses_json", text).apply(); count++ }
                    "exams.json" -> { prefs.edit().putString("exams_json", text).apply(); count++ }
                    "todos.json" -> { prefs.edit().putString("todos_json", text).apply(); count++ }
                    "gpa_courses.json" -> { prefs.edit().putString("gpa_courses_json", text).apply(); count++ }
                }
                zis.closeEntry()
                entry = zis.nextEntry
            }
        }
        return count
    }

    private fun writeZipText(zos: ZipOutputStream, name: String, content: String) {
        zos.putNextEntry(ZipEntry(name))
        zos.write(content.toByteArray(Charsets.UTF_8))
        zos.closeEntry()
    }

    private fun jsonIntList(arr: JSONArray?): List<Int> {
        if (arr == null) return emptyList()
        val out = mutableListOf<Int>()
        for (i in 0 until arr.length()) out.add(arr.optInt(i))
        return out
    }
}
