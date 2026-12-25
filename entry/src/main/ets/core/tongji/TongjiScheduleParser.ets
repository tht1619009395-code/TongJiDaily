import { COURSE_COLOR_PALETTE, CourseRecord, ExamRecord, generateId } from '../models/AppModels';
import { clampPeriod, parseWeekExpression } from './TongjiCalendar';

export interface TongjiRawCourseItem {
  name?: string;
  courseName?: string;
  courseCode?: string;
  teacher?: string;
  teacherName?: string;
  location?: string;
  roomName?: string;
  roomIdI18n?: string;
  campusName?: string;
  dayOfWeek?: number;
  day?: number;
  timeStart?: number;
  timeEnd?: number;
  periods?: number[];
  timeSpan?: number[];
  weeks?: number[];
  weeksText?: string;
  weekText?: string;
  credits?: string | number;
}

export interface TongjiRawExamItem {
  courseCode?: string;
  subject?: string;
  courseName?: string;
  examType?: string;
  examDate?: string;
  startTime?: string;
  endTime?: string;
  timeText?: string;
  examTime?: string;
  location?: string;
  roomName?: string;
  buildingName?: string;
  campusName?: string;
  seatNo?: string;
  remark?: string;
}

export interface TongjiExtractEnvelope {
  mode: string;
  source?: string;
  semesterName?: string;
  startTimeMs?: number;
  courses?: TongjiRawCourseItem[];
  exams?: TongjiRawExamItem[];
  error?: string;
}

function pad2(n: number): string {
  return n < 10 ? `0${n}` : `${n}`;
}

export function normalizeTongjiWeekday(day: number): number {
  if (day === 7 || day === 0) {
    return 0;
  }
  if (day >= 1 && day <= 6) {
    return day;
  }
  return 1;
}

export function toSundayWeekStart(dateMs: number): number {
  const d = new Date(dateMs);
  d.setHours(0, 0, 0, 0);
  const dow = d.getDay();
  d.setDate(d.getDate() - dow);
  return d.getTime();
}

function stableColorForCourseName(name: string): string {
  let hash = 0;
  for (let i = 0; i < name.length; i++) {
    hash = (hash * 31 + name.charCodeAt(i)) & 0x7fffffff;
  }
  return COURSE_COLOR_PALETTE[hash % COURSE_COLOR_PALETTE.length];
}

/**
 * 将同济 1 系统多种日期/时间表达（如 "2026-12-29 第16周 星期二 13:30-15:30"、"2026-12-29 13:30~15:30"）
 * 独立解析出标准 "YYYY-MM-DD HH:mm~HH:mm" 字符串。
 */
export function formatExamRangeString(examDate: string, startTime: string = '', endTime: string = ''): string {
  const normalized = (examDate || '')
    .replace(/年/g, '-')
    .replace(/月/g, '-')
    .replace(/日/g, ' ')
    .trim();
  const dateMatch = /(\d{4})[\-\/.](\d{1,2})[\-\/.](\d{1,2})/.exec(normalized);
  if (dateMatch === null) {
    return '';
  }
  const yyyy = dateMatch[1];
  const mm = pad2(Number.parseInt(dateMatch[2], 10));
  const dd = pad2(Number.parseInt(dateMatch[3], 10));

  let resolvedStart = (startTime || '').trim();
  let resolvedEnd = (endTime || '').trim();
  if (resolvedStart === '' || resolvedEnd === '') {
    const inlineRange = /(\d{1,2}:\d{2})\s*[~\-–—至]\s*(\d{1,2}:\d{2})/.exec(normalized);
    if (inlineRange !== null) {
      if (resolvedStart === '') {
        resolvedStart = inlineRange[1];
      }
      if (resolvedEnd === '') {
        resolvedEnd = inlineRange[2];
      }
    } else if (resolvedStart === '') {
      const singleTime = /(\d{1,2}):(\d{2})/.exec(normalized);
      if (singleTime !== null) {
        resolvedStart = `${singleTime[1]}:${singleTime[2]}`;
      }
    }
  }

  const startMatch = /(\d{1,2}):(\d{2})/.exec(resolvedStart);
  const endMatch = /(\d{1,2}):(\d{2})/.exec(resolvedEnd);
  const shNum = startMatch !== null ? Number.parseInt(startMatch[1], 10) : 8;
  const smStr = startMatch !== null ? startMatch[2] : '00';
  const ehNum = endMatch !== null ? Number.parseInt(endMatch[1], 10) : Math.min(23, shNum + 2);
  const emStr = endMatch !== null ? endMatch[2] : smStr;

  return `${yyyy}-${mm}-${dd} ${pad2(shNum)}:${smStr}~${pad2(ehNum)}:${emStr}`;
}

/**
 * 强兼容解析考试时间文本为起止毫秒时间戳：
 * 支持 "2026-12-29 第16周 星期二 13:30-15:30"、"2026-12-29 13:30~15:30"、"2026/12/29 13:30"、"2026-12-29"。
 */
export function parseTimeTextToRange(timeText: string): [number, number] {
  const formatted = formatExamRangeString(timeText, '', '');
  const m = /^(\d{4})-(\d{2})-(\d{2})\s+(\d{2}):(\d{2})~(\d{2}):(\d{2})$/.exec(formatted);
  if (!m) {
    const now = Date.now() + 7 * 86400000;
    return [now, now + 7200000];
  }
  const y = Number.parseInt(m[1], 10);
  const mo = Number.parseInt(m[2], 10) - 1;
  const d = Number.parseInt(m[3], 10);
  const sh = Number.parseInt(m[4], 10);
  const sm = Number.parseInt(m[5], 10);
  const eh = Number.parseInt(m[6], 10);
  const em = Number.parseInt(m[7], 10);
  const start = new Date(y, mo, d, sh, sm, 0, 0).getTime();
  const end = new Date(y, mo, d, eh, em, 0, 0).getTime();
  return [start, Math.max(end, start + 1800000)];
}

export function parseTongjiTimetableItems(rawItems: TongjiRawCourseItem[]): CourseRecord[] {
  const out: CourseRecord[] = [];
  const colorMap: Map<string, string> = new Map();
  let colorIdx = 0;

  for (let i = 0; i < rawItems.length; i++) {
    const r = rawItems[i];
    const name = String(r.courseName ?? r.name ?? '').trim();
    if (name === '' || /^\d+$/.test(name)) {
      continue;
    }

    const rawDay = Number(r.dayOfWeek ?? r.day ?? 1);
    const dayOfWeek = normalizeTongjiWeekday(rawDay);

    let periods: number[] = [];
    if (Array.isArray(r.periods) && r.periods.length > 0) {
      for (let k = 0; k < r.periods.length; k++) {
        const p = clampPeriod(Number(r.periods[k]));
        if (!periods.includes(p)) {
          periods.push(p);
        }
      }
    } else if (Array.isArray(r.timeSpan) && r.timeSpan.length > 0) {
      for (let k = 0; k < r.timeSpan.length; k++) {
        const p = clampPeriod(Number(r.timeSpan[k]));
        if (!periods.includes(p)) {
          periods.push(p);
        }
      }
    } else if (r.timeStart !== undefined) {
      const sp = clampPeriod(Number(r.timeStart));
      const ep = clampPeriod(Math.max(sp, Number(r.timeEnd ?? sp)));
      for (let p = sp; p <= ep; p++) {
        periods.push(p);
      }
    }
    if (periods.length === 0) {
      periods = [1, 2];
    }
    periods.sort((a, b) => a - b);

    let weeks: number[] = [];
    if (Array.isArray(r.weeks) && r.weeks.length > 0) {
      for (let k = 0; k < r.weeks.length; k++) {
        const w = Math.floor(Number(r.weeks[k]));
        if (w >= 1 && w <= 30 && !weeks.includes(w)) {
          weeks.push(w);
        }
      }
      weeks.sort((a, b) => a - b);
    } else {
      const expr = String(r.weeksText ?? r.weekText ?? '').trim();
      if (expr !== '') {
        weeks = parseWeekExpression(expr);
      }
    }
    if (weeks.length === 0) {
      weeks = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16];
    }

    const locParts: string[] = [];
    const campus = String(r.campusName ?? '').trim();
    const room = String(r.location ?? r.roomName ?? r.roomIdI18n ?? '').trim();
    if (campus !== '' && !room.includes(campus)) {
      locParts.push(campus);
    }
    if (room !== '') {
      locParts.push(room);
    }

    let color = colorMap.get(name);
    if (color === undefined) {
      color = COURSE_COLOR_PALETTE[colorIdx % COURSE_COLOR_PALETTE.length] || stableColorForCourseName(name);
      colorMap.set(name, color);
      colorIdx++;
    }

    const creditsVal = r.credits !== undefined && r.credits !== null ? String(r.credits).trim() : '';
    out.push({
      id: generateId('c'),
      name: name,
      teacher: String(r.teacherName ?? r.teacher ?? '').trim(),
      location: locParts.join(' '),
      dayOfWeek: dayOfWeek,
      periods: periods,
      weeks: weeks,
      colorHex: color,
      credits: creditsVal === '0' ? '' : creditsVal
    });
  }
  return out;
}

export function parseTongjiExamItems(rawItems: TongjiRawExamItem[]): ExamRecord[] {
  const out: ExamRecord[] = [];
  const seen: Set<string> = new Set();

  for (let i = 0; i < rawItems.length; i++) {
    const r = rawItems[i];
    const subject = String(r.courseName ?? r.subject ?? '').trim();
    if (subject === '' || /^\d+$/.test(subject)) {
      continue;
    }

    const rawDate = String(r.examDate ?? r.timeText ?? r.examTime ?? '').trim();
    const formatted = formatExamRangeString(rawDate, String(r.startTime ?? ''), String(r.endTime ?? ''));
    if (formatted === '') {
      continue;
    }
    const range = parseTimeTextToRange(formatted);

    const locParts: string[] = [];
    const campus = String(r.campusName ?? '').trim();
    const building = String(r.buildingName ?? '').trim();
    const room = String(r.location ?? r.roomName ?? '').trim();
    const seat = String(r.seatNo ?? '').trim();
    if (campus !== '' && !room.includes(campus)) {
      locParts.push(campus);
    }
    if (building !== '' && !room.includes(building)) {
      locParts.push(building);
    }
    if (room !== '') {
      locParts.push(room);
    }
    if (seat !== '') {
      locParts.push(`座${seat}`);
    }

    const dedupKey = `${subject}|${formatted}`;
    if (seen.has(dedupKey)) {
      continue;
    }
    seen.add(dedupKey);

    out.push({
      id: generateId('ex'),
      subject: subject,
      location: locParts.join(' '),
      timeText: formatted,
      examType: String(r.examType ?? '期末考试').trim() || '期末考试',
      startStampMs: range[0],
      endStampMs: range[1]
    });
  }

  out.sort((a: ExamRecord, b: ExamRecord) => a.startStampMs - b.startStampMs);
  return out;
}

export function parseExtractedCoursesJson(jsonText: string): CourseRecord[] {
  try {
    const arr = JSON.parse(jsonText) as TongjiRawCourseItem[];
    return Array.isArray(arr) ? parseTongjiTimetableItems(arr) : [];
  } catch (_e) {
    return [];
  }
}

export function parseExtractedExamsJson(jsonText: string): ExamRecord[] {
  try {
    const arr = JSON.parse(jsonText) as TongjiRawExamItem[];
    return Array.isArray(arr) ? parseTongjiExamItems(arr) : [];
  } catch (_e) {
    return [];
  }
}

/**
 * 注入同济 1 系统（1.tongji.edu.cn）的无侵入式网络响应被动观测器：
 * 仅在浏览器正常加载「我的课表」「我的考试」「校历」时缓存同源 JSON 响应，不修改任何请求或响应。
 */
export const TONGJI_NETWORK_HOOK_JS: string = `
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
        try {
          resp.clone().text().then((txt) => classifyAndStore(reqUrl, txt)).catch(() => {});
        } catch (e) {}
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
})()
`;

/**
 * 同济 1 系统三层课表提取引擎：
 * 1) 读取被动捕获的真实接口响应；
 * 2) 自动携带 sessionStorage Token + currentTermCalendar 调取 findStudentTimetab 等同源接口；
 * 3) 智能解析 ElementUI 分离表头 .el-table 及标准 HTML 周课表网格与课程列表表格。
 * 最终通过 window.tjExtractBridge.onExtractResult 异步回传 ArkTS。
 */
export const TONGJI_SCHEDULE_EXTRACT_JS: string = `
(async () => {
  const out = { mode: 'schedule', source: '', semesterName: '', startTimeMs: 0, courses: [] };

  const buildHeaders = () => {
    const h = { 'Accept': 'application/json, text/plain, */*' };
    try {
      const sid = sessionStorage.getItem('sessionid') || localStorage.getItem('sessionid') || '';
      const tok = sessionStorage.getItem('X-Token') || sessionStorage.getItem('token') || localStorage.getItem('X-Token') || localStorage.getItem('token') || sid;
      if (tok) {
        h['X-Token'] = tok;
        h['token'] = tok;
      }
      if (sid) {
        h['sessionid'] = sid;
      }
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

  const toTimestamp = (v) => {
    if (!v) return 0;
    if (typeof v === 'number') return v > 1e12 ? v : (v > 1e9 ? v * 1000 : 0);
    const s = String(v).trim().replace(/年/g, '-').replace(/月/g, '-').replace(/日/g, '');
    const t = Date.parse(s);
    return isNaN(t) ? 0 : t;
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
        if (!name || /^\\d+$/.test(name)) continue;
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
          courseCode: String(item.courseCode || item.classCode || t.courseCode || t.teachingClassId || ('TJ_' + j + '_' + k)),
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

  try {
    const sel = document.querySelector('.el-select input, .term-name, [class*="calendar"] input, [class*="term"] input, [class*="semester"] input');
    if (sel && (sel.value || sel.textContent)) {
      out.semesterName = String(sel.value || sel.textContent).trim();
    }
  } catch (e) {}

  let calendarId = '';
  const headers = buildHeaders();
  const applyCalendarObj = (obj) => {
    if (!obj || typeof obj !== 'object') return;
    const cal = obj.schoolCalendar || obj;
    if (!calendarId && (cal.id || cal.calendarId)) calendarId = String(cal.id || cal.calendarId);
    if (!out.semesterName && (cal.fullName || cal.name || cal.calendarName)) {
      out.semesterName = String(cal.fullName || cal.name || cal.calendarName).trim();
    }
    if (!out.startTimeMs) {
      out.startTimeMs = toTimestamp(cal.beginDay || cal.startDate || cal.beginTime || cal.firstDay);
    }
  };

  if (window.__tjCaptured && Array.isArray(window.__tjCaptured.calendars)) {
    for (let i = 0; i < window.__tjCaptured.calendars.length; i++) {
      const d = window.__tjCaptured.calendars[i].json && window.__tjCaptured.calendars[i].json.data;
      if (Array.isArray(d)) {
        const cur = d.find(x => x && (x.currentTermFlag === 1 || x.isCurrent === true || x.current === 1)) || d[0];
        applyCalendarObj(cur);
      } else {
        applyCalendarObj(d);
      }
    }
  }

  if (!calendarId) {
    const calUrls = [
      '/api/baseresservice/schoolCalendar/currentTermCalendar',
      '/api/baseresservice/schoolCalendar/list'
    ];
    for (let i = 0; i < calUrls.length; i++) {
      try {
        const resp = await fetch(calUrls[i], { credentials: 'include', headers: headers });
        if (!resp.ok) continue;
        const json = await resp.json();
        const d = json && json.data;
        if (Array.isArray(d)) {
          const cur = d.find(x => x && (x.currentTermFlag === 1 || x.isCurrent === true || x.current === 1)) || d[0];
          applyCalendarObj(cur);
        } else {
          applyCalendarObj(d);
        }
        if (calendarId) break;
      } catch (e) {}
    }
  }

  // 层 1：优先使用被动捕获到的真实课表接口响应
  if (window.__tjCaptured && Array.isArray(window.__tjCaptured.timetables)) {
    for (let i = 0; i < window.__tjCaptured.timetables.length; i++) {
      const list = extractListFromJson(window.__tjCaptured.timetables[i].json);
      const parsed = parseCourseJsonList(list);
      if (parsed.length > 0) {
        out.courses = parsed;
        out.source = 'captured_api';
        break;
      }
    }
  }

  // 层 2：主动调用同济 1 系统同源课表接口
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
        const json = await resp.json();
        const list = extractListFromJson(json);
        const parsed = parseCourseJsonList(list);
        if (parsed.length > 0) {
          out.courses = parsed;
          out.source = 'direct_api';
          break;
        }
      } catch (e) {}
    }
  }

  // 层 3：网页 DOM 提取（兼容 ElementUI 分离表头 .el-table 及标准 <table> 网格/列表）
  if (out.courses.length === 0) {
    const collectTablePairs = () => {
      const pairs = [];
      const seenBodies = new Set();
      document.querySelectorAll('.el-table').forEach((wrap) => {
        wrap.querySelectorAll('table').forEach(t => seenBodies.add(t));
        const ths = Array.from(wrap.querySelectorAll('.el-table__header-wrapper th')).map(el => (el.innerText || '').trim());
        const bodyTable = wrap.querySelector('.el-table__body-wrapper table');
        if (bodyTable) {
          pairs.push({ headers: ths, rows: Array.from(bodyTable.querySelectorAll('tbody tr')) });
        }
      });
      document.querySelectorAll('table').forEach((tbl) => {
        if (seenBodies.has(tbl)) return;
        const ths = Array.from(tbl.querySelectorAll('thead th, tr:first-child th')).map(el => (el.innerText || '').trim());
        const rows = Array.from(tbl.querySelectorAll('tbody tr'));
        if (rows.length > 0) {
          pairs.push({ headers: ths, rows: rows });
        }
      });
      return pairs;
    };

    const parseTimeTextIntoCourses = (courseName, code, teacher, timeText, credits) => {
      const items = [];
      if (!courseName || /^\\d+$/.test(courseName)) return items;
      const chunks = String(timeText || '').split(/[;；\\n]+/).map(s => s.trim()).filter(Boolean);
      for (let i = 0; i < chunks.length; i++) {
        const c = chunks[i];
        const dayMatch = c.match(/星期[一二三四五六日天]|周[一二三四五六日天]/);
        const periodMatch = c.match(/第?\\s*(\\d{1,2})\\s*[\\-~至到]\\s*(\\d{1,2})\\s*节|(\\d{1,2})\\s*[\\-~]\\s*(\\d{1,2})\\s*节?/);
        const weekMatch = c.match(/\\[?([0-9,~\\-、]+[（(]?[单双]?[)）]?\\s*周?)\\]?/);
        if (!dayMatch || !periodMatch) continue;
        const day = parseDayNumber(dayMatch[0]);
        const sP = Number(periodMatch[1] || periodMatch[3] || 1);
        const eP = Number(periodMatch[2] || periodMatch[4] || sP);
        if (day < 1) continue;
        let room = c.replace(dayMatch[0], '').replace(periodMatch[0], '');
        if (weekMatch) room = room.replace(weekMatch[0], '');
        room = room.replace(/[\\[\\]()（）]/g, ' ').replace(/\\s+/g, ' ').trim();
        items.push({
          courseName: courseName,
          courseCode: code,
          teacherName: teacher,
          roomName: room,
          dayOfWeek: day,
          timeStart: sP,
          timeEnd: eP,
          weeksText: weekMatch ? weekMatch[1] : '1-16周',
          credits: credits || ''
        });
      }
      return items;
    };

    try {
      const pairs = collectTablePairs();
      for (let p = 0; p < pairs.length; p++) {
        const ths = pairs[p].headers;
        const rows = pairs[p].rows;
        // 3A. 周课表网格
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
              for (let dr = 0; dr < rs; dr++) {
                for (let dc = 0; dc < cs; dc++) {
                  if (occupied[r + dr]) occupied[r + dr][colIdx + dc] = true;
                }
              }
              const day = dayColMap[colIdx];
              if (day >= 1 && day <= 7) {
                const rawText = (cell.innerText || '').trim();
                if (rawText.length >= 2) {
                  const blocks = rawText.split(/\\n\\s*\\n+/).map(b => b.trim()).filter(Boolean);
                  for (let b = 0; b < blocks.length; b++) {
                    const lines = blocks[b].split(/\\n+/).map(s => s.trim()).filter(Boolean);
                    if (lines.length === 0 || /^\\d+$/.test(lines[0])) continue;
                    const wm = blocks[b].match(/[0-9,~\\-、]+[（(]?[单双]?[)）]?周/);
                    const pm = blocks[b].match(/(\\d{1,2})\\s*[\\-~]\\s*(\\d{1,2})\\s*节/);
                    const startP = pm ? Number(pm[1]) : Math.min(11, r + 1);
                    const endP = pm ? Number(pm[2]) : Math.min(11, r + rs);
                    out.courses.push({
                      courseName: lines[0],
                      courseCode: 'DOM_G_' + r + '_' + colIdx + '_' + b,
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
          if (out.courses.length > 0) {
            out.source = 'dom_grid';
            break;
          }
        }

        // 3B. 课程列表表格
        const nameIdx = ths.findIndex(h => h.indexOf('课程名') !== -1 || h === '课程' || (h.indexOf('课程') !== -1 && h.indexOf('号') === -1 && h.indexOf('代码') === -1));
        const timeIdx = ths.findIndex(h => h.indexOf('上课时间') !== -1 || h.indexOf('时间地点') !== -1 || h.indexOf('排课') !== -1);
        if (nameIdx !== -1 && timeIdx !== -1) {
          const codeIdx = ths.findIndex(h => h.indexOf('课号') !== -1 || h.indexOf('代码') !== -1);
          const teacherIdx = ths.findIndex(h => h.indexOf('教师') !== -1);
          const creditIdx = ths.findIndex(h => h.indexOf('学分') !== -1);
          for (let r = 0; r < rows.length; r++) {
            const tds = Array.from(rows[r].querySelectorAll('td')).map(td => (td.innerText || '').trim());
            if (tds.length <= Math.max(nameIdx, timeIdx)) continue;
            const parsed = parseTimeTextIntoCourses(
              tds[nameIdx],
              codeIdx >= 0 ? tds[codeIdx] : ('DOM_L_' + r),
              teacherIdx >= 0 ? tds[teacherIdx] : '',
              tds[timeIdx],
              creditIdx >= 0 ? tds[creditIdx] : ''
            );
            for (let x = 0; x < parsed.length; x++) out.courses.push(parsed[x]);
          }
          if (out.courses.length > 0) {
            out.source = 'dom_list';
            break;
          }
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
`;

/**
 * 同济 1 系统三层考试安排提取引擎：
 * 1) 被动捕获的考试 API 响应；
 * 2) 自动携带 calendarId 与 Token 调用同济 1 系统考试接口（GET / POST）；
 * 3) 智能解析 ElementUI 分离表头 .el-table（严格按列名匹配，绝不误读序号列）。
 */
export const TONGJI_EXAM_EXTRACT_JS: string = `
(async () => {
  const out = { mode: 'exam', source: '', exams: [] };

  const buildHeaders = () => {
    const h = { 'Accept': 'application/json, text/plain, */*' };
    try {
      const sid = sessionStorage.getItem('sessionid') || localStorage.getItem('sessionid') || '';
      const tok = sessionStorage.getItem('X-Token') || sessionStorage.getItem('token') || localStorage.getItem('X-Token') || localStorage.getItem('token') || sid;
      if (tok) {
        h['X-Token'] = tok;
        h['token'] = tok;
      }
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
      if (!name || !rawDate || /^\\d+$/.test(name)) continue;
      let start = String(it.startTime || it.beginTime || '').trim();
      let end = String(it.endTime || '').trim();
      if ((!start || !end) && rawDate) {
        const tm = rawDate.match(/(\\d{1,2}:\\d{2})\\s*[~\\-–—至]\\s*(\\d{1,2}:\\d{2})/);
        if (tm) {
          if (!start) start = tm[1];
          if (!end) end = tm[2];
        }
      }
      res.push({
        courseCode: String(it.courseCode || it.classCode || it.courseNo || ('TJ_EXAM_' + (j + 1))),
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

  // 层 1：被动捕获的真实接口响应
  if (window.__tjCaptured && Array.isArray(window.__tjCaptured.exams)) {
    for (let i = 0; i < window.__tjCaptured.exams.length; i++) {
      const list = extractListFromJson(window.__tjCaptured.exams[i].json);
      const parsed = parseExamJsonList(list);
      if (parsed.length > 0) {
        out.exams = parsed;
        out.source = 'captured_api';
        break;
      }
    }
  }

  // 层 2：主动查询同济 1 系统考试接口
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
        const json = await resp.json();
        const parsed = parseExamJsonList(extractListFromJson(json));
        if (parsed.length > 0) {
          out.exams = parsed;
          out.source = 'direct_api';
          break;
        }
      } catch (e) {}
    }

    if (out.exams.length === 0) {
      const postEndpoints = [
        '/api/arrangementservice/examArrange/studentExamQuery',
        '/api/examinationservice/examArrange/studentExamQuery'
      ];
      const postHeaders = Object.assign({ 'Content-Type': 'application/json' }, headers);
      const bodyStr = JSON.stringify({
        pageNum_: 1,
        pageSize_: 100,
        condition: calendarId ? { calendarId: Number(calendarId) || calendarId } : {}
      });
      for (let i = 0; i < postEndpoints.length; i++) {
        try {
          const resp = await fetch(postEndpoints[i], { method: 'POST', credentials: 'include', headers: postHeaders, body: bodyStr });
          if (!resp.ok) continue;
          const json = await resp.json();
          const parsed = parseExamJsonList(extractListFromJson(json));
          if (parsed.length > 0) {
            out.exams = parsed;
            out.source = 'direct_api_post';
            break;
          }
        } catch (e) {}
      }
    }
  }

  // 层 3：网页 DOM 表格提取（支持 ElementUI 分离表头 .el-table，绝不误读序号列）
  if (out.exams.length === 0) {
    try {
      const pairs = [];
      const seen = new Set();
      document.querySelectorAll('.el-table').forEach((wrap) => {
        wrap.querySelectorAll('table').forEach(t => seen.add(t));
        const ths = Array.from(wrap.querySelectorAll('.el-table__header-wrapper th')).map(el => (el.innerText || '').trim());
        const bodyTbl = wrap.querySelector('.el-table__body-wrapper table');
        if (bodyTbl) {
          pairs.push({ headers: ths, rows: Array.from(bodyTbl.querySelectorAll('tbody tr')) });
        }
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
          if (/^\\d+$/.test(t)) continue;
          if (/^[A-Za-z0-9\\-_]{4,}$/.test(t)) continue;
          if (/20\\d{2}[\\-\\/.年]/.test(t)) continue;
          if (/^(正常|期末|期中|缓考|重修|补考|已安排|未安排|四平路校区|嘉定校区|沪西校区|沪北校区)$/.test(t)) continue;
          if (/[\\u4e00-\\u9fa5A-Za-z]{2,}/.test(t)) return t;
        }
        return '';
      };

      for (let p = 0; p < pairs.length; p++) {
        const ths = pairs[p].headers;
        const rows = pairs[p].rows;
        const nameIdx = ths.findIndex(h => h.indexOf('课程名') !== -1 || h.indexOf('科目') !== -1 || h === '课程' || (h.indexOf('课程') !== -1 && h.indexOf('号') === -1 && h.indexOf('代码') === -1));
        const codeIdx = ths.findIndex(h => h.indexOf('课号') !== -1 || h.indexOf('代码') !== -1);
        const roomIdx = ths.findIndex(h => h.indexOf('考场') !== -1 || h.indexOf('教室') !== -1 || h.indexOf('地点') !== -1);
        const seatIdx = ths.findIndex(h => h.indexOf('座位') !== -1);
        const campusIdx = ths.findIndex(h => h.indexOf('校区') !== -1);
        const typeIdx = ths.findIndex(h => h.indexOf('类型') !== -1 || h.indexOf('性质') !== -1 || h.indexOf('方式') !== -1);

        for (let r = 0; r < rows.length; r++) {
          const tds = Array.from(rows[r].querySelectorAll('td')).map(td => (td.innerText || '').trim());
          if (tds.length < 3) continue;
          const rowText = tds.join(' ');
          const dm = rowText.match(/(\\d{4}[\\-\\/.年]\\d{1,2}[\\-\\/.月]\\d{1,2}日?)/);
          if (!dm) continue;
          const tm = rowText.match(/(\\d{1,2}:\\d{2})\\s*[~\\-–—至]\\s*(\\d{1,2}:\\d{2})/);
          const roomVal = (roomIdx >= 0 && tds[roomIdx]) ? tds[roomIdx] : (tds.find(t => /(楼|教室|馆|室|考场)/.test(t) && !/20\\d{2}/.test(t)) || '');
          let courseName = (nameIdx >= 0 && tds[nameIdx] && !/^\\d+$/.test(tds[nameIdx]))
            ? tds[nameIdx]
            : pickSubjectFallback(tds, dm[1], roomVal);
          if (!courseName) continue;
          out.exams.push({
            courseCode: (codeIdx >= 0 && tds[codeIdx]) ? tds[codeIdx] : ('TJ_EXAM_' + (r + 1)),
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
        if (out.exams.length > 0) {
          out.source = 'dom_table';
          break;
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
`;
