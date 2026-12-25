package com.tongji.daily.core

import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.UUID

/**
 * 同济 1 系统三层课表 / 考试提取与解析引擎（1:1 对齐鸿蒙版 TongjiScheduleParser.ets）。
 */
fun normalizeTongjiWeekday(day: Int): Int = when {
    day == 7 || day == 0 -> 0
    day in 1..6 -> day
    else -> 1
}

private fun pad2(n: Int): String = if (n < 10) "0$n" else "$n"

/**
 * 将同济 1 系统多种日期/时间格式（如 "2026-12-29 第16周 星期二 13:30-15:30"、"2026-12-29 13:30~15:30"）
 * 统一解析为 "YYYY-MM-DD HH:mm~HH:mm"。
 */
fun formatExamRangeString(examDate: String, startTime: String = "", endTime: String = ""): String {
    val normalized = examDate
        .replace("年", "-")
        .replace("月", "-")
        .replace("日", " ")
        .trim()
    val dateMatch = Regex("(\\d{4})[-/.](\\d{1,2})[-/.](\\d{1,2})").find(normalized) ?: return ""
    val yyyy = dateMatch.groupValues[1]
    val mm = pad2(dateMatch.groupValues[2].toIntOrNull() ?: return "")
    val dd = pad2(dateMatch.groupValues[3].toIntOrNull() ?: return "")

    var resolvedStart = startTime.trim()
    var resolvedEnd = endTime.trim()
    if (resolvedStart.isEmpty() || resolvedEnd.isEmpty()) {
        val inlineRange = Regex("(\\d{1,2}:\\d{2})\\s*[~\\-–—至]\\s*(\\d{1,2}:\\d{2})").find(normalized)
        if (inlineRange != null) {
            if (resolvedStart.isEmpty()) resolvedStart = inlineRange.groupValues[1]
            if (resolvedEnd.isEmpty()) resolvedEnd = inlineRange.groupValues[2]
        } else if (resolvedStart.isEmpty()) {
            val single = Regex("(\\d{1,2}):(\\d{2})").find(normalized)
            if (single != null) resolvedStart = "${single.groupValues[1]}:${single.groupValues[2]}"
        }
    }

    val startM = Regex("(\\d{1,2}):(\\d{2})").find(resolvedStart)
    val endM = Regex("(\\d{1,2}):(\\d{2})").find(resolvedEnd)
    val sh = startM?.groupValues?.get(1)?.toIntOrNull() ?: 8
    val sm = startM?.groupValues?.get(2) ?: "00"
    val eh = endM?.groupValues?.get(1)?.toIntOrNull() ?: (sh + 2).coerceAtMost(23)
    val em = endM?.groupValues?.get(2) ?: sm
    return "$yyyy-$mm-$dd ${pad2(sh)}:$sm~${pad2(eh)}:$em"
}

/**
 * 强兼容解析考试时间文本为起止毫秒时间戳（返回 Pair(startMs, endMs)，无法解析返回 null）。
 */
fun parseExamRangeMillis(timeText: String): Pair<Long, Long>? {
    val formatted = formatExamRangeString(timeText)
    val m = Regex("^(\\d{4})-(\\d{2})-(\\d{2})\\s+(\\d{2}):(\\d{2})~(\\d{2}):(\\d{2})$").find(formatted) ?: return null
    val y = m.groupValues[1].toInt()
    val mo = m.groupValues[2].toInt() - 1
    val d = m.groupValues[3].toInt()
    val sh = m.groupValues[4].toInt()
    val sm = m.groupValues[5].toInt()
    val eh = m.groupValues[6].toInt()
    val em = m.groupValues[7].toInt()
    val startCal = Calendar.getInstance().apply {
        set(y, mo, d, sh, sm, 0)
        set(Calendar.MILLISECOND, 0)
    }
    val endCal = Calendar.getInstance().apply {
        set(y, mo, d, eh, em, 0)
        set(Calendar.MILLISECOND, 0)
    }
    val startMs = startCal.timeInMillis
    val endMs = maxOf(endCal.timeInMillis, startMs + 30 * 60_000L)
    return startMs to endMs
}

fun parseTongjiTimetableArray(arr: JSONArray): List<CourseItem> {
    val out = mutableListOf<CourseItem>()
    val colorMap = mutableMapOf<String, String>()
    var colorIdx = 0

    for (i in 0 until arr.length()) {
        val r = arr.optJSONObject(i) ?: continue
        val name = r.optString("courseName").ifBlank { r.optString("name") }.trim()
        if (name.isBlank() || Regex("^\\d+$").matches(name)) continue

        val rawDay = if (r.has("dayOfWeek")) r.optInt("dayOfWeek", 1) else r.optInt("day", 1)
        val dayOfWeek = normalizeTongjiWeekday(rawDay)

        val periods = mutableListOf<Int>()
        val periodsArr = r.optJSONArray("periods") ?: r.optJSONArray("timeSpan")
        if (periodsArr != null && periodsArr.length() > 0) {
            for (k in 0 until periodsArr.length()) {
                val p = clampPeriodIndex(periodsArr.optInt(k, 1))
                if (p !in periods) periods.add(p)
            }
        } else if (r.has("timeStart")) {
            val sp = clampPeriodIndex(r.optInt("timeStart", 1))
            val ep = clampPeriodIndex(maxOf(sp, r.optInt("timeEnd", sp)))
            for (p in sp..ep) periods.add(p)
        }
        if (periods.isEmpty()) periods.addAll(listOf(1, 2))
        periods.sort()

        var weeks = mutableListOf<Int>()
        val weeksArr = r.optJSONArray("weeks")
        if (weeksArr != null && weeksArr.length() > 0) {
            for (k in 0 until weeksArr.length()) {
                val w = weeksArr.optInt(k, -1)
                if (w in 1..30 && w !in weeks) weeks.add(w)
            }
            weeks.sort()
        } else {
            val expr = r.optString("weeksText").ifBlank { r.optString("weekText") }.trim()
            if (expr.isNotEmpty()) weeks = parseWeekExpression(expr).toMutableList()
        }
        if (weeks.isEmpty()) weeks = (1..16).toMutableList()

        val locParts = mutableListOf<String>()
        val campus = r.optString("campusName").trim()
        val room = r.optString("location").ifBlank {
            r.optString("roomName").ifBlank { r.optString("roomIdI18n") }
        }.trim()
        if (campus.isNotEmpty() && !room.contains(campus)) locParts.add(campus)
        if (room.isNotEmpty()) locParts.add(room)

        val color = colorMap.getOrPut(name) {
            val c = COURSE_PRESET_COLORS[colorIdx % COURSE_PRESET_COLORS.size]
            colorIdx++
            c
        }

        val credits = r.optString("credits").trim().let { if (it == "0") "" else it }
        out.add(
            CourseItem(
                id = UUID.randomUUID().toString(),
                name = name,
                teacher = r.optString("teacherName").ifBlank { r.optString("teacher") }.trim(),
                location = locParts.joinToString(" "),
                dayOfWeek = dayOfWeek,
                timeSpan = periods,
                weekOfTerm = weeks,
                colorHex = color,
                credits = credits
            )
        )
    }
    return out
}

fun parseTongjiExamArray(arr: JSONArray): List<ExamItem> {
    val out = mutableListOf<ExamItem>()
    val seen = mutableSetOf<String>()

    for (i in 0 until arr.length()) {
        val r = arr.optJSONObject(i) ?: continue
        val subject = r.optString("courseName").ifBlank { r.optString("subject") }.trim()
        if (subject.isBlank() || Regex("^\\d+$").matches(subject)) continue

        val rawDate = r.optString("examDate").ifBlank {
            r.optString("timeText").ifBlank { r.optString("examTime") }
        }.trim()
        val formatted = formatExamRangeString(rawDate, r.optString("startTime"), r.optString("endTime"))
        if (formatted.isBlank()) continue

        val locParts = mutableListOf<String>()
        val campus = r.optString("campusName").trim()
        val building = r.optString("buildingName").trim()
        val room = r.optString("location").ifBlank { r.optString("roomName") }.trim()
        val seat = r.optString("seatNo").trim()
        if (campus.isNotEmpty() && !room.contains(campus)) locParts.add(campus)
        if (building.isNotEmpty() && !room.contains(building)) locParts.add(building)
        if (room.isNotEmpty()) locParts.add(room)
        if (seat.isNotEmpty()) locParts.add("座$seat")

        if (!seen.add("$subject|$formatted")) continue
        out.add(
            ExamItem(
                id = UUID.randomUUID().toString(),
                subject = subject,
                type = r.optString("examType").trim().ifBlank { "期末考试" },
                location = locParts.joinToString(" "),
                startTimeText = formatted,
                note = r.optString("remark").trim()
            )
        )
    }
    return out.sortedBy { parseExamRangeMillis(it.startTimeText)?.first ?: Long.MAX_VALUE }
}

/**
 * 同济 1 系统无侵入网络响应被动观测器（WebView 打开 1.tongji.edu.cn 时注入）。
 */
val TONGJI_NETWORK_HOOK_JS: String = """
(() => {
  if (window.__tjNetHooked) return 'already';
  window.__tjNetHooked = true;
  window.__tjCaptured = { calendars: [], timetables: [], exams: [] };
  const classifyAndStore = (url, text) => {
    try {
      if (!url || !text || text.length < 2) return;
      const u = String(url).toLowerCase();
      if (u.indexOf('/api/') === -1 && u.indexOf('tongji.edu.cn') === -1) return;
      const trimmed = text.trim();
      if (trimmed[0] !== '{' && trimmed[0] !== '[') return;
      const json = JSON.parse(trimmed);
      if (u.indexOf('calendar') !== -1 || u.indexOf('term') !== -1) {
        window.__tjCaptured.calendars.unshift({ url: url, json: json, ts: Date.now() });
        if (window.__tjCaptured.calendars.length > 6) window.__tjCaptured.calendars.length = 6;
      }
      if (u.indexOf('timetab') !== -1 || u.indexOf('schedule') !== -1 || u.indexOf('mycourse') !== -1 || u.indexOf('studentcourse') !== -1 || u.indexOf('coursetable') !== -1) {
        window.__tjCaptured.timetables.unshift({ url: url, json: json, ts: Date.now() });
        if (window.__tjCaptured.timetables.length > 8) window.__tjCaptured.timetables.length = 8;
      }
      if (u.indexOf('exam') !== -1 || u.indexOf('kaoshi') !== -1) {
        window.__tjCaptured.exams.unshift({ url: url, json: json, ts: Date.now() });
        if (window.__tjCaptured.exams.length > 8) window.__tjCaptured.exams.length = 8;
      }
    } catch (e) {}
  };
  if (typeof window.fetch === 'function') {
    const origFetch = window.fetch.bind(window);
    window.fetch = function(input, init) {
      const reqUrl = typeof input === 'string' ? input : (input && input.url ? input.url : '');
      return origFetch(input, init).then((resp) => {
        try { resp.clone().text().then((txt) => classifyAndStore(reqUrl, txt)).catch(() => {}); } catch (e) {}
        return resp;
      });
    };
  }
  if (window.XMLHttpRequest) {
    const origOpen = XMLHttpRequest.prototype.open;
    const origSend = XMLHttpRequest.prototype.send;
    XMLHttpRequest.prototype.open = function(method, url) {
      this.__tjUrl = url ? String(url) : '';
      return origOpen.apply(this, arguments);
    };
    XMLHttpRequest.prototype.send = function() {
      this.addEventListener('load', function() {
        try {
          if (this.responseType === '' || this.responseType === 'text') {
            classifyAndStore(this.__tjUrl, this.responseText);
          }
        } catch (e) {}
      });
      return origSend.apply(this, arguments);
    };
  }
  return 'ok';
})();
""".trimIndent()

/**
 * 同济 1 系统三层课表提取引擎（被动捕获 + 同源接口 + ElementUI .el-table 分离表头 DOM 兜底）。
 */
val TONGJI_SCHEDULE_EXTRACT_JS: String = """
(async () => {
  const out = { mode: 'schedule', source: '', semesterName: '', startTimeMs: 0, courses: [] };
  const buildHeaders = () => {
    const h = { 'Accept': 'application/json, text/plain, */*' };
    try {
      const sid = sessionStorage.getItem('sessionid') || localStorage.getItem('sessionid') || '';
      const tok = sessionStorage.getItem('X-Token') || sessionStorage.getItem('token') || localStorage.getItem('X-Token') || localStorage.getItem('token') || sid;
      if (tok) { h['X-Token'] = tok; h['token'] = tok; }
      if (sid) { h['sessionid'] = sid; }
    } catch (e) {}
    return h;
  };
  const parseDayNumber = (val) => {
    if (typeof val === 'number' && val >= 1 && val <= 7) return val;
    const s = String(val || '').trim();
    if (/^[1-7]$/.test(s)) return Number(s);
    if (s.indexOf('一') !== -1 || /mon/i.test(s)) return 1;
    if (s.indexOf('二') !== -1 || /tue/i.test(s)) return 2;
    if (s.indexOf('三') !== -1 || /wed/i.test(s)) return 3;
    if (s.indexOf('四') !== -1 || /thu/i.test(s)) return 4;
    if (s.indexOf('五') !== -1 || /fri/i.test(s)) return 5;
    if (s.indexOf('六') !== -1 || /sat/i.test(s)) return 6;
    if (s.indexOf('日') !== -1 || s.indexOf('天') !== -1 || /sun/i.test(s)) return 7;
    return 0;
  };
  const extractListFromJson = (json) => {
    if (!json) return [];
    if (Array.isArray(json)) return json;
    if (Array.isArray(json.data)) return json.data;
    if (json.data && Array.isArray(json.data.list)) return json.data.list;
    if (json.data && Array.isArray(json.data.rows)) return json.data.rows;
    if (json.data && Array.isArray(json.data.records)) return json.data.records;
    if (json.data && Array.isArray(json.data.timeTableList)) return json.data.timeTableList;
    if (json.data && Array.isArray(json.data.courseList)) return json.data.courseList;
    return [];
  };
  const parseCourseJsonList = (list) => {
    const res = [];
    for (let j = 0; j < list.length; j++) {
      const item = list[j] || {};
      const times = Array.isArray(item.timeTableList) && item.timeTableList.length > 0
        ? item.timeTableList
        : (Array.isArray(item.arrangeInfo) && item.arrangeInfo.length > 0
          ? item.arrangeInfo
          : (Array.isArray(item.classTime) && item.classTime.length > 0 ? item.classTime : [item]));
      for (let k = 0; k < times.length; k++) {
        const t = times[k] || {};
        const name = String(item.courseName || t.courseName || item.name || '').trim();
        if (!name || /^\d+$/.test(name)) continue;
        const day = parseDayNumber(t.dayOfWeek || t.weekDay || t.weekday || item.dayOfWeek || item.weekDay || 0);
        const start = Number(t.timeStart || t.startTime || t.startNode || t.beginTime || item.timeStart || item.startTime || 0);
        const end = Number(t.timeEnd || t.endTime || t.endNode || item.timeEnd || item.endTime || start);
        if (day < 1 || start < 1) continue;
        const teacherRaw = t.teacherName || item.teacherName || item.teachers || t.teachers || '';
        const teacher = Array.isArray(teacherRaw)
          ? teacherRaw.map(x => (typeof x === 'string' ? x : (x.teacherName || x.name || ''))).filter(Boolean).join('、')
          : String(teacherRaw || '');
        const weeksArr = Array.isArray(t.weeks) ? t.weeks : (Array.isArray(item.weeks) ? item.weeks : []);
        const weeksStr = String(t.weeksStr || t.weekStr || t.weeksText || t.weekInfo || item.weeksStr || item.weekStr || item.weeksText || '');
        res.push({
          courseName: name,
          teacherName: teacher,
          roomName: String(t.roomIdI18n || t.roomName || t.classroom || t.room || item.roomIdI18n || item.roomName || ''),
          campusName: String(t.campusI18n || t.campusName || t.campus || item.campusI18n || item.campusName || ''),
          dayOfWeek: day,
          timeStart: start,
          timeEnd: end >= start ? end : start,
          weeks: weeksArr,
          weeksText: weeksStr,
          credits: item.credits !== undefined ? String(item.credits) : (item.credit !== undefined ? String(item.credit) : '')
        });
      }
    }
    return res;
  };

  const headers = buildHeaders();
  let calendarId = '';
  try {
    const resp = await fetch('/api/baseresservice/schoolCalendar/currentTermCalendar', { credentials: 'include', headers: headers });
    if (resp.ok) {
      const j = await resp.json();
      const cal = (j && j.data && j.data.schoolCalendar) || (j && j.data) || {};
      if (cal.id || cal.calendarId) calendarId = String(cal.id || cal.calendarId);
    }
  } catch (e) {}

  if (window.__tjCaptured && Array.isArray(window.__tjCaptured.timetables)) {
    for (let i = 0; i < window.__tjCaptured.timetables.length; i++) {
      const parsed = parseCourseJsonList(extractListFromJson(window.__tjCaptured.timetables[i].json));
      if (parsed.length > 0) { out.courses = parsed; out.source = 'captured_api'; break; }
    }
  }
  if (out.courses.length === 0) {
    const q = calendarId ? ('?calendarId=' + encodeURIComponent(calendarId)) : '';
    const endpoints = [
      '/api/electionservice/reportManagement/findStudentTimetab' + q,
      '/api/electionservice/reportManagement/findStudentTimetab',
      '/api/arrangementservice/manualArrange/findStudentTimetable' + q,
      '/api/electionservice/student/findStudentTimetable' + q,
      '/api/arrangementservice/student/findStudentTimetable' + q
    ];
    for (let i = 0; i < endpoints.length; i++) {
      try {
        const resp = await fetch(endpoints[i], { credentials: 'include', headers: headers });
        if (!resp.ok) continue;
        const parsed = parseCourseJsonList(extractListFromJson(await resp.json()));
        if (parsed.length > 0) { out.courses = parsed; out.source = 'direct_api'; break; }
      } catch (e) {}
    }
  }
  if (out.courses.length === 0) {
    try {
      const pairs = [];
      const seenBodies = new Set();
      document.querySelectorAll('.el-table').forEach((wrap) => {
        wrap.querySelectorAll('table').forEach(t => seenBodies.add(t));
        const ths = Array.from(wrap.querySelectorAll('.el-table__header-wrapper th')).map(el => (el.innerText || '').trim());
        const bodyTable = wrap.querySelector('.el-table__body-wrapper table');
        if (bodyTable) pairs.push({ headers: ths, rows: Array.from(bodyTable.querySelectorAll('tbody tr')) });
      });
      document.querySelectorAll('table').forEach((tbl) => {
        if (seenBodies.has(tbl)) return;
        const ths = Array.from(tbl.querySelectorAll('thead th, tr:first-child th')).map(el => (el.innerText || '').trim());
        const rows = Array.from(tbl.querySelectorAll('tbody tr'));
        if (rows.length > 0) pairs.push({ headers: ths, rows: rows });
      });
      for (let p = 0; p < pairs.length; p++) {
        const ths = pairs[p].headers;
        const rows = pairs[p].rows;
        const dayColMap = {};
        for (let h = 0; h < ths.length; h++) {
          const d = parseDayNumber(ths[h]);
          if (d >= 1 && d <= 7) dayColMap[h] = d;
        }
        if (Object.keys(dayColMap).length >= 5) {
          const occupied = [];
          for (let r = 0; r < rows.length; r++) occupied[r] = {};
          for (let r = 0; r < rows.length; r++) {
            const cells = Array.from(rows[r].querySelectorAll('td, th'));
            let colIdx = 0;
            for (let ci = 0; ci < cells.length; ci++) {
              while (occupied[r][colIdx]) colIdx++;
              const cell = cells[ci];
              const rs = Math.max(1, Number(cell.getAttribute('rowspan') || 1));
              const cs = Math.max(1, Number(cell.getAttribute('colspan') || 1));
              for (let dr = 0; dr < rs; dr++) for (let dc = 0; dc < cs; dc++) if (occupied[r + dr]) occupied[r + dr][colIdx + dc] = true;
              const day = dayColMap[colIdx];
              if (day >= 1 && day <= 7) {
                const rawText = (cell.innerText || '').trim();
                if (rawText.length >= 2) {
                  const blocks = rawText.split(/\n\s*\n+/).map(b => b.trim()).filter(Boolean);
                  for (let b = 0; b < blocks.length; b++) {
                    const lines = blocks[b].split(/\n+/).map(s => s.trim()).filter(Boolean);
                    if (lines.length === 0 || /^\d+$/.test(lines[0])) continue;
                    const wm = blocks[b].match(/[0-9,~\-、]+[（(]?[单双]?[)）]?周/);
                    const pm = blocks[b].match(/(\d{1,2})\s*[\-~]\s*(\d{1,2})\s*节/);
                    const startP = pm ? Number(pm[1]) : Math.min(11, r + 1);
                    const endP = pm ? Number(pm[2]) : Math.min(11, r + rs);
                    out.courses.push({
                      courseName: lines[0],
                      teacherName: lines.length > 1 ? lines[1] : '',
                      roomName: lines.length > 2 ? lines[lines.length - 1] : '',
                      dayOfWeek: day,
                      timeStart: startP,
                      timeEnd: Math.max(startP, endP),
                      weeksText: wm ? wm[0] : '1-16周',
                      credits: ''
                    });
                  }
                }
              }
              colIdx += cs;
            }
          }
          if (out.courses.length > 0) { out.source = 'dom_grid'; break; }
        }
      }
    } catch (e) {}
  }
  try {
    if (window.tjExtractBridge && typeof window.tjExtractBridge.onExtractResult === 'function') {
      window.tjExtractBridge.onExtractResult(JSON.stringify(out));
    }
  } catch (e) {}
})();
""".trimIndent()

/**
 * 同济 1 系统三层考试提取引擎。
 */
val TONGJI_EXAM_EXTRACT_JS: String = """
(async () => {
  const out = { mode: 'exam', source: '', exams: [] };
  const buildHeaders = () => {
    const h = { 'Accept': 'application/json, text/plain, */*' };
    try {
      const sid = sessionStorage.getItem('sessionid') || localStorage.getItem('sessionid') || '';
      const tok = sessionStorage.getItem('X-Token') || sessionStorage.getItem('token') || localStorage.getItem('X-Token') || localStorage.getItem('token') || sid;
      if (tok) { h['X-Token'] = tok; h['token'] = tok; }
      if (sid) h['sessionid'] = sid;
    } catch (e) {}
    return h;
  };
  const extractListFromJson = (json) => {
    if (!json) return [];
    if (Array.isArray(json)) return json;
    if (Array.isArray(json.data)) return json.data;
    if (json.data && Array.isArray(json.data.list)) return json.data.list;
    if (json.data && Array.isArray(json.data.rows)) return json.data.rows;
    if (json.data && Array.isArray(json.data.records)) return json.data.records;
    return [];
  };
  const parseExamJsonList = (list) => {
    const res = [];
    for (let j = 0; j < list.length; j++) {
      const it = list[j] || {};
      const name = String(it.courseName || it.examCourseName || it.name || '').trim();
      const rawDate = String(it.examDate || it.examTime || it.date || it.examDateStr || it.time || '').trim();
      if (!name || !rawDate || /^\d+$/.test(name)) continue;
      let start = String(it.startTime || it.beginTime || '').trim();
      let end = String(it.endTime || '').trim();
      if ((!start || !end) && rawDate) {
        const tm = rawDate.match(/(\d{1,2}:\d{2})\s*[~\-–—至]\s*(\d{1,2}:\d{2})/);
        if (tm) { if (!start) start = tm[1]; if (!end) end = tm[2]; }
      }
      res.push({
        courseName: name,
        examType: String(it.examTypeName || it.examTypeI18n || it.examType || it.examNature || '期末考试'),
        examDate: rawDate,
        startTime: start,
        endTime: end,
        roomName: String(it.roomName || it.roomIdI18n || it.examRoom || it.classroom || it.place || ''),
        buildingName: String(it.buildingName || it.buildingI18n || ''),
        campusName: String(it.campusName || it.campusI18n || it.campus || ''),
        seatNo: it.seatNo !== undefined && it.seatNo !== null ? String(it.seatNo) : (it.seatNumber ? String(it.seatNumber) : ''),
        remark: String(it.remark || it.examModeName || '')
      });
    }
    return res;
  };
  if (window.__tjCaptured && Array.isArray(window.__tjCaptured.exams)) {
    for (let i = 0; i < window.__tjCaptured.exams.length; i++) {
      const parsed = parseExamJsonList(extractListFromJson(window.__tjCaptured.exams[i].json));
      if (parsed.length > 0) { out.exams = parsed; out.source = 'captured_api'; break; }
    }
  }
  if (out.exams.length === 0) {
    const headers = buildHeaders();
    let calendarId = '';
    try {
      const calResp = await fetch('/api/baseresservice/schoolCalendar/currentTermCalendar', { credentials: 'include', headers: headers });
      if (calResp.ok) {
        const calJson = await calResp.json();
        const cal = (calJson && calJson.data && calJson.data.schoolCalendar) || (calJson && calJson.data) || {};
        if (cal.id || cal.calendarId) calendarId = String(cal.id || cal.calendarId);
      }
    } catch (e) {}
    const q = calendarId ? ('?calendarId=' + encodeURIComponent(calendarId)) : '';
    const getEndpoints = [
      '/api/arrangementservice/examArrange/studentExamQuery' + q,
      '/api/examinationservice/examArrange/studentExamQuery' + q,
      '/api/examinationservice/student/findStudentExams' + q,
      '/api/arrangementservice/student/findStudentExams' + q
    ];
    for (let i = 0; i < getEndpoints.length; i++) {
      try {
        const resp = await fetch(getEndpoints[i], { credentials: 'include', headers: headers });
        if (!resp.ok) continue;
        const parsed = parseExamJsonList(extractListFromJson(await resp.json()));
        if (parsed.length > 0) { out.exams = parsed; out.source = 'direct_api'; break; }
      } catch (e) {}
    }
    if (out.exams.length === 0) {
      const postHeaders = Object.assign({ 'Content-Type': 'application/json' }, headers);
      const bodyStr = JSON.stringify({ pageNum_: 1, pageSize_: 100, condition: calendarId ? { calendarId: Number(calendarId) || calendarId } : {} });
      for (const ep of ['/api/arrangementservice/examArrange/studentExamQuery', '/api/examinationservice/examArrange/studentExamQuery']) {
        try {
          const resp = await fetch(ep, { method: 'POST', credentials: 'include', headers: postHeaders, body: bodyStr });
          if (!resp.ok) continue;
          const parsed = parseExamJsonList(extractListFromJson(await resp.json()));
          if (parsed.length > 0) { out.exams = parsed; out.source = 'direct_api_post'; break; }
        } catch (e) {}
      }
    }
  }
  if (out.exams.length === 0) {
    try {
      const pairs = [];
      const seen = new Set();
      document.querySelectorAll('.el-table').forEach((wrap) => {
        wrap.querySelectorAll('table').forEach(t => seen.add(t));
        const ths = Array.from(wrap.querySelectorAll('.el-table__header-wrapper th')).map(el => (el.innerText || '').trim());
        const bodyTbl = wrap.querySelector('.el-table__body-wrapper table');
        if (bodyTbl) pairs.push({ headers: ths, rows: Array.from(bodyTbl.querySelectorAll('tbody tr')) });
      });
      document.querySelectorAll('table').forEach((tbl) => {
        if (seen.has(tbl)) return;
        const ths = Array.from(tbl.querySelectorAll('thead th, tr:first-child th')).map(el => (el.innerText || '').trim());
        const rows = Array.from(tbl.querySelectorAll('tbody tr'));
        if (rows.length > 0) pairs.push({ headers: ths, rows: rows });
      });
      const pickSubjectFallback = (tds, dateText, roomText) => {
        for (let k = 0; k < tds.length; k++) {
          const t = tds[k];
          if (!t || t === dateText || t === roomText) continue;
          if (/^\d+$/.test(t) || /^[A-Za-z0-9\-_]{4,}$/.test(t) || /20\d{2}[\-\/.年]/.test(t)) continue;
          if (/^(正常|期末|期中|缓考|重修|补考|已安排|未安排|四平路校区|嘉定校区|沪西校区|沪北校区)$/.test(t)) continue;
          if (/[\u4e00-\u9fa5A-Za-z]{2,}/.test(t)) return t;
        }
        return '';
      };
      for (let p = 0; p < pairs.length; p++) {
        const ths = pairs[p].headers;
        const rows = pairs[p].rows;
        const nameIdx = ths.findIndex(h => h.indexOf('课程名') !== -1 || h.indexOf('科目') !== -1 || h === '课程' || (h.indexOf('课程') !== -1 && h.indexOf('号') === -1 && h.indexOf('代码') === -1));
        const roomIdx = ths.findIndex(h => h.indexOf('考场') !== -1 || h.indexOf('教室') !== -1 || h.indexOf('地点') !== -1);
        const seatIdx = ths.findIndex(h => h.indexOf('座位') !== -1);
        const campusIdx = ths.findIndex(h => h.indexOf('校区') !== -1);
        const typeIdx = ths.findIndex(h => h.indexOf('类型') !== -1 || h.indexOf('性质') !== -1 || h.indexOf('方式') !== -1);
        for (let r = 0; r < rows.length; r++) {
          const tds = Array.from(rows[r].querySelectorAll('td')).map(td => (td.innerText || '').trim());
          if (tds.length < 3) continue;
          const rowText = tds.join(' ');
          const dm = rowText.match(/(\d{4}[\-\/.年]\d{1,2}[\-\/.月]\d{1,2}日?)/);
          if (!dm) continue;
          const tm = rowText.match(/(\d{1,2}:\d{2})\s*[~\-–—至]\s*(\d{1,2}:\d{2})/);
          const roomVal = (roomIdx >= 0 && tds[roomIdx]) ? tds[roomIdx] : (tds.find(t => /(楼|教室|馆|室|考场)/.test(t) && !/20\d{2}/.test(t)) || '');
          const courseName = (nameIdx >= 0 && tds[nameIdx] && !/^\d+$/.test(tds[nameIdx])) ? tds[nameIdx] : pickSubjectFallback(tds, dm[1], roomVal);
          if (!courseName) continue;
          out.exams.push({
            courseName: courseName,
            examType: (typeIdx >= 0 && tds[typeIdx]) ? tds[typeIdx] : '期末考试',
            examDate: dm[1],
            startTime: tm ? tm[1] : '08:00',
            endTime: tm ? tm[2] : '10:00',
            roomName: roomVal,
            buildingName: '',
            campusName: (campusIdx >= 0 && tds[campusIdx]) ? tds[campusIdx] : '',
            seatNo: (seatIdx >= 0 && tds[seatIdx]) ? tds[seatIdx] : '',
            remark: ''
          });
        }
        if (out.exams.length > 0) { out.source = 'dom_table'; break; }
      }
    } catch (e) {}
  }
  try {
    if (window.tjExtractBridge && typeof window.tjExtractBridge.onExtractResult === 'function') {
      window.tjExtractBridge.onExtractResult(JSON.stringify(out));
    }
  } catch (e) {}
})();
""".trimIndent()
