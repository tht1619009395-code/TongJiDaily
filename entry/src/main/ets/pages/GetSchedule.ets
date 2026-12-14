import { webview } from '@kit.ArkWeb';
import { ExceptionPrompt, MarginType } from '@kit.ArkUI';
import ScheduleManager from '../utils/Classes/ScheduleManager';
import PasswordDialog from '../view/PasswordDialog';
import accountInfoProvider from '../utils/Encryption';
import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import { fillInformationJS, truncateString } from '../utils/tools';
import UnifiedPreferences, { PASSWORD_KEY, REMIND_KEY, UID_KEY } from '../utils/UnifyPreference';
import { classAttribute, COVER_MODE, semesterAttribute } from '../constants/ScheduleSources';
import {
  parseTongjiExamItems,
  parseTongjiTimetableItems,
  TongjiRawCourseItem,
  TongjiRawExamItem,
  toSundayWeekStart
} from '../utils/tongji/TongjiScheduleParser';
import { resolveTongjiCalendarWeek } from '../utils/tongji/TongjiCalendar';

const TONGJI_ONE_HOME_URL: string = 'https://1.tongji.edu.cn/';

interface TongjiExtractEnvelope {
  mode: string;
  source?: string;
  semesterName?: string;
  startTimeMs?: number;
  courses?: TongjiRawCourseItem[];
  exams?: TongjiRawExamItem[];
  error?: string;
}

/**
 * 提供给 ArkWeb 的统一 JS Bridge：
 * 保留 infoProvider.getUID / getPassword（兼容自动填充），并新增异步提取回调 onExtractResult，
 * 彻底解决 ArkWeb runJavaScript 无法等待 async Promise 的问题。
 */
class TongjiExtractBridge {
  private onResultCallback: (payloadJson: string) => void;

  constructor(onResultCallback: (payloadJson: string) => void) {
    this.onResultCallback = onResultCallback;
  }

  getUID(): string {
    return accountInfoProvider.getUID();
  }

  getPassword(): string {
    return accountInfoProvider.getPassword();
  }

  onExtractResult(payloadJson: string): void {
    this.onResultCallback(payloadJson);
  }
}

/**
 * 注入同济 1 系统（1.tongji.edu.cn）的无侵入式网络响应被动观测器：
 * 仅在浏览器正常加载「我的课表」「我的考试」「校历」时顺带缓存 JSON 响应，不修改任何请求或响应。
 */
const TONGJI_NETWORK_HOOK_JS: string = `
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
 * 1) 优先读取被动捕获的真实接口响应；
 * 2) 自动携带 sessionStorage Token + currentTermCalendar 调取 findStudentTimetab 等接口；
 * 3) 智能解析网页已渲染的 ElementUI/HTML 周课表网格与课程列表表格。
 * 最终通过 infoProvider.onExtractResult 异步回传 ArkTS。
 */
const TONGJI_SCHEDULE_EXTRACT_JS: string = `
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
        if (!name) continue;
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
          credits: item.credits !== undefined ? String(item.credits) : (item.credit !== undefined ? String(item.credit) : '0')
        });
      }
    }
    return res;
  };

  // 读取页面上已选中的学期名称
  try {
    const sel = document.querySelector('.el-select input, .term-name, [class*="calendar"] input, [class*="term"] input, [class*="semester"] input');
    if (sel && (sel.value || sel.textContent)) {
      out.semesterName = String(sel.value || sel.textContent).trim();
    }
  } catch (e) {}

  // 获取当前学期 calendarId、学期名和开学日期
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

  // 层 2：主动调用同济 1 系统同源课表接口（带 calendarId 与 X-Token）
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
        const ths = Array.from(wrap.querySelectorAll('.el-table__header-wrapper th')).map(el => (el.innerText || '').trim());
        const bodyTable = wrap.querySelector('.el-table__body-wrapper table');
        if (bodyTable) {
          seenBodies.add(bodyTable);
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
          credits: credits || '0'
        });
      }
      return items;
    };

    try {
      const pairs = collectTablePairs();
      for (let p = 0; p < pairs.length; p++) {
        const ths = pairs[p].headers;
        const rows = pairs[p].rows;
        // 3A. 判定是否为周课表网格（表头含周一..周五）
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
                    if (lines.length === 0) continue;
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
                      credits: '0'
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

        // 3B. 判定是否为课程列表表格（含 课程名称 + 上课时间/地点）
        const nameIdx = ths.findIndex(h => h.indexOf('课程名') !== -1 || h === '课程');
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
              creditIdx >= 0 ? tds[creditIdx] : '0'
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
    if (window.infoProvider && typeof window.infoProvider.onExtractResult === 'function') {
      window.infoProvider.onExtractResult(JSON.stringify(out));
    }
  } catch (e) {}
})();
`;

/**
 * 同济 1 系统三层考试安排提取引擎：
 * 1) 被动捕获的考试 API 响应；
 * 2) 自动携带 calendarId 与 Token 调用同济 1 系统考试接口（GET / POST）；
 * 3) 智能解析 ElementUI 分离表头 .el-table 及移动端卡片列表。
 */
const TONGJI_EXAM_EXTRACT_JS: string = `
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
      if (!name || !rawDate) continue;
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

  // 层 3：网页 DOM 表格与卡片提取（支持 ElementUI 分离表头 .el-table）
  if (out.exams.length === 0) {
    try {
      const pairs = [];
      const seen = new Set();
      document.querySelectorAll('.el-table').forEach((wrap) => {
        const ths = Array.from(wrap.querySelectorAll('.el-table__header-wrapper th')).map(el => (el.innerText || '').trim());
        const bodyTbl = wrap.querySelector('.el-table__body-wrapper table');
        if (bodyTbl) {
          seen.add(bodyTbl);
          pairs.push({ headers: ths, rows: Array.from(bodyTbl.querySelectorAll('tbody tr')) });
        }
      });
      document.querySelectorAll('table').forEach((tbl) => {
        if (seen.has(tbl)) return;
        const ths = Array.from(tbl.querySelectorAll('thead th, tr:first-child th')).map(el => (el.innerText || '').trim());
        const rows = Array.from(tbl.querySelectorAll('tbody tr'));
        if (rows.length > 0) pairs.push({ headers: ths, rows: rows });
      });

      for (let p = 0; p < pairs.length; p++) {
        const ths = pairs[p].headers;
        const rows = pairs[p].rows;
        const nameIdx = ths.findIndex(h => h.indexOf('课程名') !== -1 || h === '课程');
        const codeIdx = ths.findIndex(h => h.indexOf('课号') !== -1 || h.indexOf('代码') !== -1);
        const roomIdx = ths.findIndex(h => h.indexOf('考场') !== -1 || h.indexOf('教室') !== -1 || h.indexOf('地点') !== -1);
        const seatIdx = ths.findIndex(h => h.indexOf('座位') !== -1);
        const campusIdx = ths.findIndex(h => h.indexOf('校区') !== -1);
        const typeIdx = ths.findIndex(h => h.indexOf('类型') !== -1 || h.indexOf('性质') !== -1);

        for (let r = 0; r < rows.length; r++) {
          const tds = Array.from(rows[r].querySelectorAll('td')).map(td => (td.innerText || '').trim());
          if (tds.length < 3) continue;
          const rowText = tds.join(' ');
          const dm = rowText.match(/(\\d{4}[\\-\\/.年]\\d{1,2}[\\-\\/.月]\\d{1,2}日?)/);
          if (!dm) continue;
          const tm = rowText.match(/(\\d{1,2}:\\d{2})\\s*[~\\-–—至]\\s*(\\d{1,2}:\\d{2})/);
          const courseName = (nameIdx >= 0 && tds[nameIdx]) ? tds[nameIdx] : (tds[1] || tds[0] || '未知课程');
          out.exams.push({
            courseCode: (codeIdx >= 0 && tds[codeIdx]) ? tds[codeIdx] : ('TJ_EXAM_' + (r + 1)),
            courseName: courseName,
            examType: (typeIdx >= 0 && tds[typeIdx]) ? tds[typeIdx] : '期末考试',
            examDate: dm[1],
            startTime: tm ? tm[1] : '08:00',
            endTime: tm ? tm[2] : '10:00',
            roomName: (roomIdx >= 0 && tds[roomIdx]) ? tds[roomIdx] : '',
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
    if (window.infoProvider && typeof window.infoProvider.onExtractResult === 'function') {
      window.infoProvider.onExtractResult(JSON.stringify(out));
    }
  } catch (e) {}
})();
`;

function normalizeImportUrl(raw: Object): string {
  const s = raw as string;
  if (s.includes('/myCourses') || s.includes('/myExams')) {
    return TONGJI_ONE_HOME_URL;
  }
  return s;
}

function inferImportMode(raw: Object): string {
  const s = (raw as string).toLowerCase();
  return s.includes('exam') ? 'exam' : 'schedule';
}

@Builder
export function GetBuilder(_name: string, param?: Object[]) {
  if (param && param.length >= 3) {
    TongjiGetSchedulePage({
      title: param[0] as ResourceStr,
      url: normalizeImportUrl(param[1]),
      importMode: param[2] as string
    });
  } else if (param && param.length >= 2) {
    TongjiGetSchedulePage({
      title: param[0] as ResourceStr,
      url: normalizeImportUrl(param[1]),
      importMode: inferImportMode(param[1])
    });
  } else {
    TongjiGetSchedulePage();
  }
}

@Entry
@Component
struct TongjiGetSchedulePage {
  webviewController: webview.WebviewController = new webview.WebviewController();
  title: ResourceStr = '导入同济课表';
  url: string = TONGJI_ONE_HOME_URL;
  importMode: string = 'schedule';
  webBackPress: boolean = UnifiedPreferences.getBoolSync('webBackPress', true);
  // 网页自动深色模式默认常驻开启

  @State loadingProgress: number = 0;
  @State loadError: string = '';
  @State showGetHint: boolean = true;
  @State isExtracting: boolean = false;
  @State showSelectTerm: boolean = false;
  @State semesterName: string = '同济新学期';
  @State startTime: number = toSundayWeekStart(Date.now());
  @State selectIndex: number = ScheduleManager.displaySemester;
  @State semesters: semesterAttribute[] = ScheduleManager.semesters;

  private parsedCourses: classAttribute[] = [];
  private haveTriedLogin: boolean = false;
  private extractTimer: number = -1;
  private bridge: TongjiExtractBridge = new TongjiExtractBridge((payloadJson: string) => {
    this.handleExtractResult(payloadJson);
  });
  pathStack: NavPathStack = new NavPathStack();

  dialogController: CustomDialogController = new CustomDialogController({
    builder: PasswordDialog({
      isFromSetting: false,
      onConfirm: () => {
        this.haveTriedLogin = true;
        this.webviewController.runJavaScript(fillInformationJS);
      }
    }),
    autoCancel: false
  });

  aboutToDisappear(): void {
    this.clearExtractTimer();
  }

  private clearExtractTimer(): void {
    if (this.extractTimer !== -1) {
      clearTimeout(this.extractTimer);
      this.extractTimer = -1;
    }
  }

  private isExamMode(): boolean {
    return this.importMode === 'exam' || this.url.toLowerCase().includes('exam');
  }

  private toast(msg: ResourceStr): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
    } catch (_e) {
      // ignore
    }
  }

  private handleExtractClick(): void {
    if (this.isExtracting) {
      return;
    }
    const currentUrl = this.webviewController.getUrl();
    if (!currentUrl.includes('1.tongji.edu.cn')) {
      this.toast('请先完成同济统一身份认证登录，进入 1.tongji.edu.cn 后再点击提取');
      return;
    }

    this.isExtracting = true;
    this.clearExtractTimer();
    this.extractTimer = setTimeout(() => {
      if (this.isExtracting) {
        this.isExtracting = false;
        this.toast('网页提取超时，请确认已打开对应课表/考试页面后重试');
      }
    }, 10000);

    const script = this.isExamMode() ? TONGJI_EXAM_EXTRACT_JS : TONGJI_SCHEDULE_EXTRACT_JS;
    try {
      this.webviewController.runJavaScript(script, (error) => {
        if (error) {
          this.clearExtractTimer();
          this.isExtracting = false;
          this.toast(this.isExamMode() ? $r('app.string.get_exam_info_err_msg') : '提取课表失败，请重试');
        }
      });
    } catch (_e) {
      this.clearExtractTimer();
      this.isExtracting = false;
      this.toast('网页尚未就绪，请稍后重试');
    }
  }

  private handleExtractResult(payloadJson: string): void {
    this.clearExtractTimer();
    this.isExtracting = false;
    try {
      const payload = JSON.parse(payloadJson) as TongjiExtractEnvelope;
      if (payload.mode === 'exam' || this.isExamMode()) {
        const exams = parseTongjiExamItems(payload.exams ?? []);
        if (exams.length === 0) {
          this.toast('暂未检测到考试数据，请在同济 1 系统内打开「我的考试 / 排考查询」页面后再点提取');
          return;
        }
        this.toast(`成功提取 ${exams.length} 场考试`);
        this.pathStack.pop(JSON.stringify(exams));
        return;
      }

      const courses = parseTongjiTimetableItems(payload.courses ?? []);
      if (courses.length === 0) {
        this.toast('暂未检测到课程表，请在同济 1 系统内打开「我的课表」页面后再点提取');
        return;
      }
      const calFallback = resolveTongjiCalendarWeek(Date.now());
      this.parsedCourses = courses;
      this.semesterName = (payload.semesterName && payload.semesterName !== '')
        ? payload.semesterName
        : calFallback.semesterName;
      this.startTime = payload.startTimeMs && payload.startTimeMs > 0
        ? toSundayWeekStart(payload.startTimeMs)
        : calFallback.sundayBeginTime;
      this.semesters = ScheduleManager.semesters;
      this.showSelectTerm = true;
    } catch (_e) {
      this.toast(this.isExamMode() ? $r('app.string.auto_get_exam_info_fail_msg') : '解析同济课表数据失败，请刷新页面后重试');
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Web({ src: this.url, controller: this.webviewController })
          .javaScriptProxy({
            object: this.bridge,
            name: 'infoProvider',
            methodList: ['getUID', 'getPassword', 'onExtractResult'],
            controller: this.webviewController,
            asyncMethodList: []
          })
          .domStorageAccess(true)
          .databaseAccess(true)
          .fileAccess(true)
          .javaScriptAccess(true)
          .mixedMode(MixedMode.All)
          .multiWindowAccess(true)
          .onWindowNew((event) => {
            if (event && event.targetUrl) {
              this.webviewController.loadUrl(event.targetUrl);
            }
            if (event && event.handler) {
              event.handler.setWebController(null);
            }
          })
          .width('100%')
          .height('100%')
          .backgroundColor(BackgroundImage.pageBgColor)
          .darkMode(WebDarkMode.Auto)
          .forceDarkAccess(true)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
          .onErrorReceive((event) => {
            if (event && event.request.isMainFrame()) {
              this.loadError = event.error.getErrorInfo();
            }
          })
          .onProgressChange((event) => {
            if (event) {
              this.loadingProgress = event.newProgress;
            }
          })
          .onPageBegin(() => {
            this.loadError = '';
          })
          .onPageEnd(() => {
            const currentUrl = this.webviewController.getUrl();
            if (currentUrl.includes('1.tongji.edu.cn')) {
              this.webviewController.runJavaScript(TONGJI_NETWORK_HOOK_JS, () => {});
            }
            if (!this.haveTriedLogin && (currentUrl.includes('iam.tongji.edu.cn') || currentUrl.includes('ids.tongji.edu.cn'))) {
              if (!(UnifiedPreferences.hasSync(UID_KEY) && UnifiedPreferences.hasSync(PASSWORD_KEY))) {
                if (UnifiedPreferences.getBoolSync(REMIND_KEY, true)) {
                  this.dialogController.open();
                }
              } else {
                this.haveTriedLogin = true;
                this.webviewController.runJavaScript(fillInformationJS, () => {});
              }
            }
          })

        if (this.loadError !== '') {
          Column() {
            Column() {
              Image($r('app.media.thinking'))
                .layoutWeight(1)
                .objectFit(ImageFit.Contain)
                .constraintSize({ maxWidth: '60%', maxHeight: 300 })
              Text($r('app.string.network_error'))
                .fontWeight(FontWeight.Bold)
                .fontSize(26)
                .fontColor($r('app.color.red'))
              Text($r('app.string.network_error_explain', this.loadError))
                .textAlign(TextAlign.Center)
                .margin({ top: 6, bottom: 10 })
              Row({ space: 6 }) {
                Button($r('app.string.refresh'))
                  .onClick(() => this.webviewController.refresh())
                Button($r('app.string.close_this_hint'))
                  .onClick(() => {
                    this.loadError = '';
                  })
              }
            }
            .padding({ left: 12, right: 12 })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .backgroundColor(BackgroundImage.pageBgColor)
        }

        ExceptionPrompt({
          options: {
            tip: this.isExamMode()
              ? '登录同济 1 系统进入「我的考试」后，点右上角「提取考试」导入'
              : '登录同济 1 系统进入「我的课表」后，点右上角「提取课表」导入',
            marginType: MarginType.DEFAULT_MARGIN,
            marginTop: 7,
            isShown: this.showGetHint,
            icon: $r('app.media.lightbulb')
          },
          onTipClick: () => {
            this.showGetHint = false;
          }
        })

        Line()
          .visibility(this.loadingProgress === 100 ? Visibility.None : Visibility.Visible)
          .width(`${this.loadingProgress}%`)
          .height(3)
          .startPoint([0, 0])
          .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor);
      }
      .height('100%')
      .width('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
    }
    .title(this.customTitle(), {
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .hideBackButton(true)
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
    .onBackPressed(() => {
      if (this.webBackPress && this.webviewController.accessStep(-1)) {
        this.webviewController.backward();
        return true;
      }
      this.webviewController.terminateRenderProcess();
      if (!this.isExamMode()) {
        this.pathStack.pop(this.selectIndex);
        return true;
      }
      return false;
    })
  }

  @Builder
  customTitle() {
    Row({ space: 6 }) {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.close'))
          .height(20)
          .draggable(false)
      }
      .height(38)
      .width(38)
      .onClick(() => {
        this.webviewController.terminateRenderProcess();
        this.pathStack.pop(this.isExamMode() ? '' : this.selectIndex);
      })

      Text(this.title)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.normal_text'))
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.refresh'))
          .height(20)
          .draggable(false)
      }
      .height(38)
      .width(38)
      .onClick(() => this.webviewController.refresh())

      Button() {
        Row({ space: 4 }) {
          if (this.isExtracting) {
            LoadingProgress()
              .width(14)
              .height(14)
              .color(Color.White)
          }
          Text(this.isExtracting ? '提取中' : (this.isExamMode() ? '提取考试' : '提取课表'))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
        }
        .padding({ left: 12, right: 12 })
      }
      .height(36)
      .borderRadius(18)
      .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
      .enabled(!this.isExtracting)
      .onClick(() => this.handleExtractClick())
      .bindSheet($$this.showSelectTerm, this.selectTerm(), {
        detents: [SheetSize.LARGE],
        preferType: SheetType.CENTER,
        backgroundColor: Color.Transparent,
        blurStyle: BlurStyle.Regular,
        enableOutsideInteractive: false,
        enableFloatingDragBar: true,
        title: { title: `已提取 ${this.parsedCourses.length} 门课程`, subtitle: '新建或选择已有学期以保存课表' }
      })
    }
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center)
    .height(56)
    .width('100%')
  }

  @Builder
  selectTerm() {
    Column() {
      Row() {
        Text('名称')
          .margin({ left: 40 })
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
        Text('学期开始日期')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
      }
      .justifyContent(FlexAlign.SpaceBetween)
      .margin({ bottom: 6 })
      .width('100%')

      Scroll() {
        Column() {
          Row({ space: 5 }) {
            Image($r('app.media.add'))
              .width(25)
              .height(25)
            Text($r('app.string.new_semester', this.semesterName))
              .layoutWeight(1)
            Text(new Date(this.startTime).toLocaleString('zh-cn', { year: 'numeric', month: '2-digit', day: '2-digit' }))
          }
          .height(50)
          .width('100%')
          .onClick(() => {
            ScheduleManager.newSemester(
              this.semesterName,
              '从同济 1 系统导入',
              this.startTime,
              Date.now(),
              0,
              this.parsedCourses
            );
            this.semesters = ScheduleManager.semesters;
            this.selectIndex = this.semesters.length - 1;
            this.showSelectTerm = false;
            this.toast($r('app.string.have_saved', truncateString(this.semesterName, 10)));
            this.webviewController.terminateRenderProcess();
            this.pathStack.pop(this.selectIndex);
          })

          ForEach(this.semesters, (singleTerm: semesterAttribute, index: number) => {
            Divider();
            Row({ space: 5 }) {
              Image($r('app.media.selected'))
                .width(25)
                .height(25)
                .visibility(index === this.selectIndex ? Visibility.Visible : Visibility.Hidden);
              Text(singleTerm.name)
                .layoutWeight(1)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(new Date(singleTerm.beginTime).toLocaleString('zh-cn', { year: 'numeric', month: '2-digit', day: '2-digit' }))
            }
            .alignItems(VerticalAlign.Center)
            .height(50)
            .width('100%')
            .onClick(() => {
              this.selectIndex = index;
            })
          })
        }
        .width('100%')
        .padding({ left: 10, right: 10 })
      }
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: false })
      .width('100%')
      .align(Alignment.Top)
      .layoutWeight(1)

      Text($r('app.string.retain_color_priority'))
        .margin({ top: 5, bottom: 5 })

      if (this.semesters.length > 0 && this.selectIndex >= 0 && this.selectIndex < this.semesters.length) {
        Row({ space: 8 }) {
          Button($r('app.string.append'))
            .buttonStyle(ButtonStyleMode.NORMAL)
            .fontColor(presetColor[BackgroundImage.themeColor].accentColor)
            .layoutWeight(1)
            .onClick(() => {
              ScheduleManager.coverExistSemester(this.selectIndex, this.parsedCourses, COVER_MODE.APPEND, true);
              this.showSelectTerm = false;
              this.toast($r('app.string.have_appended', truncateString(this.semesters[this.selectIndex].name, 10)));
              this.webviewController.terminateRenderProcess();
              this.pathStack.pop(this.selectIndex);
            })

          Button($r('app.string.cover'))
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .fontColor(presetColor[BackgroundImage.themeColor].accentColor)
            .layoutWeight(1)
            .onClick(() => {
              ScheduleManager.coverExistSemester(this.selectIndex, this.parsedCourses, COVER_MODE.COVER, true);
              this.showSelectTerm = false;
              this.toast($r('app.string.have_covered', truncateString(this.semesters[this.selectIndex].name, 10)));
              this.webviewController.terminateRenderProcess();
              this.pathStack.pop(this.selectIndex);
            })

          Button($r('app.string.cover_duplicate'))
            .buttonStyle(ButtonStyleMode.EMPHASIZED)
            .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
            .layoutWeight(2)
            .onClick(() => {
              ScheduleManager.coverExistSemester(this.selectIndex, this.parsedCourses, COVER_MODE.COVER_DUPLICATE, true);
              this.showSelectTerm = false;
              this.toast($r('app.string.have_covered', truncateString(this.semesters[this.selectIndex].name, 10)));
              this.webviewController.terminateRenderProcess();
              this.pathStack.pop(this.selectIndex);
            })
        }
        .width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, bottom: 16 })
  }
}
