import { COURSE_COLOR_PALETTE, CourseRecord, ExamRecord, generateId } from '../models/AppModels';
import { clampPeriod, parseWeekExpression } from './TongjiCalendar';

interface RawCourseItem {
  name?: string;
  courseName?: string;
  teacher?: string;
  teacherName?: string;
  location?: string;
  roomIdI18n?: string;
  dayOfWeek?: number;
  day?: number;
  periods?: number[];
  timeSpan?: number[];
  weeks?: number[];
  weekText?: string;
  credits?: string | number;
}

interface RawExamItem {
  subject?: string;
  courseName?: string;
  location?: string;
  roomName?: string;
  timeText?: string;
  examTime?: string;
  examType?: string;
}

export function parseTimeTextToRange(timeText: string): [number, number] {
  const clean = (timeText || '').trim();
  const m = /(\d{4})-(\d{1,2})-(\d{1,2})\s+(\d{1,2}):(\d{2})(?:\s*[~-]\s*(\d{1,2}):(\d{2}))?/.exec(clean);
  if (!m) {
    const now = Date.now() + 7 * 86400000;
    return [now, now + 7200000];
  }
  const y = Number.parseInt(m[1], 10);
  const mo = Number.parseInt(m[2], 10) - 1;
  const d = Number.parseInt(m[3], 10);
  const sh = Number.parseInt(m[4], 10);
  const sm = Number.parseInt(m[5], 10);
  const start = new Date(y, mo, d, sh, sm, 0, 0).getTime();
  let end = start + 7200000;
  if (m[6] && m[7]) {
    end = new Date(y, mo, d, Number.parseInt(m[6], 10), Number.parseInt(m[7], 10), 0, 0).getTime();
  }
  return [start, Math.max(end, start + 1800000)];
}

export function parseExtractedCoursesJson(jsonText: string): CourseRecord[] {
  const out: CourseRecord[] = [];
  const colorMap: Map<string, string> = new Map();
  let colorIdx = 0;

  try {
    const arr = JSON.parse(jsonText) as RawCourseItem[];
    if (!Array.isArray(arr)) {
      return [];
    }
    for (let i = 0; i < arr.length; i++) {
      const r = arr[i];
      const name = String(r.name ?? r.courseName ?? '').trim();
      if (name === '') {
        continue;
      }
      const rawDay = Number(r.dayOfWeek ?? r.day ?? 1);
      const dayOfWeek = rawDay === 7 ? 0 : (rawDay >= 0 && rawDay <= 6 ? rawDay : 1);

      const rawPeriods = Array.isArray(r.periods) ? r.periods : (Array.isArray(r.timeSpan) ? r.timeSpan : [1, 2]);
      const periods: number[] = [];
      for (let k = 0; k < rawPeriods.length; k++) {
        const p = clampPeriod(Number(rawPeriods[k]));
        if (!periods.includes(p)) {
          periods.push(p);
        }
      }
      periods.sort((a, b) => a - b);

      let weeks: number[] = [];
      if (Array.isArray(r.weeks) && r.weeks.length > 0) {
        for (let k = 0; k < r.weeks.length; k++) {
          const w = Number(r.weeks[k]);
          if (w >= 1 && w <= 20 && !weeks.includes(w)) {
            weeks.push(w);
          }
        }
      } else if (r.weekText) {
        weeks = parseWeekExpression(String(r.weekText));
      }
      if (weeks.length === 0) {
        weeks = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16];
      }

      let color = colorMap.get(name);
      if (color === undefined) {
        color = COURSE_COLOR_PALETTE[colorIdx % COURSE_COLOR_PALETTE.length];
        colorMap.set(name, color);
        colorIdx++;
      }

      out.push({
        id: generateId('c'),
        name: name,
        teacher: String(r.teacher ?? r.teacherName ?? '').trim(),
        location: String(r.location ?? r.roomIdI18n ?? '').trim(),
        dayOfWeek: dayOfWeek,
        periods: periods.length > 0 ? periods : [1, 2],
        weeks: weeks,
        colorHex: color,
        credits: r.credits !== undefined ? String(r.credits).trim() : ''
      });
    }
  } catch (_e) {
    return [];
  }
  return out;
}

export function parseExtractedExamsJson(jsonText: string): ExamRecord[] {
  const out: ExamRecord[] = [];
  try {
    const arr = JSON.parse(jsonText) as RawExamItem[];
    if (!Array.isArray(arr)) {
      return [];
    }
    for (let i = 0; i < arr.length; i++) {
      const r = arr[i];
      const subject = String(r.subject ?? r.courseName ?? '').trim();
      if (subject === '') {
        continue;
      }
      const timeText = String(r.timeText ?? r.examTime ?? '').trim();
      const range = parseTimeTextToRange(timeText);
      out.push({
        id: generateId('ex'),
        subject: subject,
        location: String(r.location ?? r.roomName ?? '').trim(),
        timeText: timeText || '待定',
        examType: String(r.examType ?? '期末考试').trim(),
        startStampMs: range[0],
        endStampMs: range[1]
      });
    }
  } catch (_e) {
    return [];
  }
  return out;
}

/** 注入同济 1 系统页面提取课程表的轻量脚本 */
export const TONGJI_SCHEDULE_EXTRACT_JS: string = `
(function(){
  try {
    var out = [];
    var rows = document.querySelectorAll('table tr');
    rows.forEach(function(tr){
      var tds = tr.querySelectorAll('td');
      if (tds.length >= 6) {
        var name = (tds[1] && tds[1].innerText || '').trim();
        var teacher = (tds[3] && tds[3].innerText || '').trim();
        var arrange = (tds[5] && tds[5].innerText || '').trim();
        if (name && arrange) {
          var dm = /星期([一二三四五六日天])/.exec(arrange);
          var dayMap = {'一':1,'二':2,'三':3,'四':4,'五':5,'六':6,'日':0,'天':0};
          var pm = /(\\d+)-(\\d+)节/.exec(arrange);
          var wm = /([0-9,\\-单双]+周)/.exec(arrange);
          var periods = [1, 2];
          if (pm) {
            periods = [];
            for (var p = parseInt(pm[1]); p <= parseInt(pm[2]); p++) periods.push(p);
          }
          out.push({
            name: name,
            teacher: teacher,
            location: arrange.split(/\\s+/).pop() || '',
            dayOfWeek: dm ? (dayMap[dm[1]] ?? 1) : 1,
            periods: periods,
            weekText: wm ? wm[1] : '1-16周'
          });
        }
      }
    });
    return JSON.stringify(out);
  } catch(e) { return '[]'; }
})();
`;
