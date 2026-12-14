import {
  classAttribute,
  clampPeriodIndex
} from '../../constants/ScheduleSources';
import { examAttribute } from '../ExamStorage';
import { DEFAULT_PRIORITY, SubmitChannel, TodoItem, TodoType } from '../TodoStorage';

/**
 * 同济大学 1 系统（1.tongji.edu.cn）课表、考试与 Canvas 作业纯函数解析器。
 */

export interface TongjiRawCourseItem {
  courseName?: string;
  courseCode?: string;
  teacherName?: string;
  roomName?: string;
  campusName?: string;
  dayOfWeek?: number;
  timeStart?: number;
  timeEnd?: number;
  weeks?: number[];
  weeksText?: string;
  credits?: string | number;
}

export interface TongjiRawExamItem {
  courseCode?: string;
  courseName?: string;
  examType?: string;
  examDate?: string;
  startTime?: string;
  endTime?: string;
  roomName?: string;
  buildingName?: string;
  campusName?: string;
  seatNo?: string;
  remark?: string;
}

export interface CanvasRawTodoItem {
  title?: string;
  courseName?: string;
  description?: string;
  dueAt?: string;
  htmlUrl?: string;
}

const COURSE_PALETTE: string[] = [
  '#80B7D3E8', '#80A8D8B9', '#80F2C6A0', '#80D4B5E8',
  '#80F2B5C4', '#80A8D5D8', '#80E6D29A', '#80B8C7F0'
];

/**
 * 解析中文周次表达，例如：
 * - "1-16周" -> [1..16]
 * - "1-15(单)" / "1-15单周" -> [1,3,...,15]
 * - "2-16(双)" / "2-16双周" -> [2,4,...,16]
 * - "1,3,5-8周" -> [1,3,5,6,7,8]
 */
export function parseWeekExpression(expr: string): number[] {
  const cleaned = expr.replace(/第/g, '').replace(/周/g, '').trim();
  if (cleaned === '') {
    return [];
  }
  const resultSet: Set<number> = new Set();
  const segments = cleaned.split(/[,，、;；\s]+/);
  for (let i = 0; i < segments.length; i++) {
    const seg = segments[i].trim();
    if (seg === '') {
      continue;
    }
    const isOdd = seg.includes('单');
    const isEven = seg.includes('双');
    const numeric = seg.replace(/[^\d\-~]/g, '');
    const rangeMatch = /^(\d+)[\-~](\d+)$/.exec(numeric);
    if (rangeMatch !== null) {
      const start = Math.max(1, Number(rangeMatch[1]));
      const end = Math.min(30, Number(rangeMatch[2]));
      for (let w = start; w <= end; w++) {
        if (isOdd && w % 2 === 0) {
          continue;
        }
        if (isEven && w % 2 !== 0) {
          continue;
        }
        resultSet.add(w);
      }
    } else if (/^\d+$/.test(numeric)) {
      const w = Number(numeric);
      if (w >= 1 && w <= 30) {
        resultSet.add(w);
      }
    }
  }
  const sorted: number[] = [];
  resultSet.forEach((w: number) => sorted.push(w));
  sorted.sort((a: number, b: number): number => a - b);
  return sorted;
}

/**
 * 同济教务通常使用 1=周一..7=周日；本应用课表网格使用 0=周日, 1=周一..6=周六。
 */
export function normalizeTongjiWeekday(day: number): number {
  if (day === 7 || day === 0) {
    return 0;
  }
  if (day >= 1 && day <= 6) {
    return day;
  }
  return 1;
}

/**
 * 将同济周一开学的日期时间戳对齐为该周周日 00:00:00，
 * 以兼容 Schedule.ets 的 Sunday-first 周网格计算（不产生 1 天偏移）。
 */
export function toSundayWeekStart(dateMs: number): number {
  const d = new Date(dateMs);
  d.setHours(0, 0, 0, 0);
  const dow = d.getDay(); // 0=Sun..6=Sat
  d.setDate(d.getDate() - dow);
  return d.getTime();
}

function stableColorForName(name: string): string {
  let hash = 0;
  for (let i = 0; i < name.length; i++) {
    hash = (hash * 31 + name.charCodeAt(i)) & 0x7fffffff;
  }
  return COURSE_PALETTE[hash % COURSE_PALETTE.length];
}

export function parseTongjiTimetableItems(rawItems: TongjiRawCourseItem[]): classAttribute[] {
  const results: classAttribute[] = [];
  for (let i = 0; i < rawItems.length; i++) {
    const raw = rawItems[i];
    const name = (raw.courseName ?? '').trim();
    if (name === '') {
      continue;
    }

    const startP = clampPeriodIndex(raw.timeStart ?? 1);
    const endP = clampPeriodIndex(Math.max(startP, raw.timeEnd ?? startP));
    const timeSpan: number[] = [];
    for (let p = startP; p <= endP; p++) {
      timeSpan.push(p);
    }

    let weeks: number[] = [];
    if (Array.isArray(raw.weeks) && raw.weeks.length > 0) {
      for (let w = 0; w < raw.weeks.length; w++) {
        const val = Math.floor(raw.weeks[w]);
        if (val >= 1 && val <= 30 && !weeks.includes(val)) {
          weeks.push(val);
        }
      }
      weeks.sort((a: number, b: number): number => a - b);
    } else if (raw.weeksText !== undefined && raw.weeksText.trim() !== '') {
      weeks = parseWeekExpression(raw.weeksText);
    }
    if (weeks.length === 0) {
      weeks = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16];
    }

    const locationParts: string[] = [];
    if (raw.campusName !== undefined && raw.campusName.trim() !== '') {
      locationParts.push(raw.campusName.trim());
    }
    if (raw.roomName !== undefined && raw.roomName.trim() !== '') {
      locationParts.push(raw.roomName.trim());
    }

    const course: classAttribute = {
      name: name,
      teacher: (raw.teacherName ?? '').trim(),
      weekOfTerm: weeks,
      timeSpan: timeSpan,
      dayOfWeek: normalizeTongjiWeekday(raw.dayOfWeek ?? 1),
      location: locationParts.join(' '),
      id: (raw.courseCode ?? `TJ_${i + 1}`).trim(),
      color: stableColorForName(name),
      priority: 5,
      credits: raw.credits !== undefined ? String(raw.credits) : '0'
    };
    results.push(course);
  }
  return results;
}

function pad2(n: number): string {
  return n < 10 ? `0${n}` : `${n}`;
}

/**
 * 把日期与起止时间统一格式化为 ExamManager 要求的 `"YYYY-MM-DD HH:mm~HH:mm"`。
 */
export function formatExamRangeString(examDate: string, startTime: string, endTime: string): string {
  const normalizedDate = examDate.replace(/年/g, '-').replace(/月/g, '-').replace(/日/g, ' ');
  const dateMatch = /(\d{4})[\-\/.](\d{1,2})[\-\/.](\d{1,2})/.exec(normalizedDate);
  if (dateMatch === null) {
    return '';
  }
  const yyyy = dateMatch[1];
  const mm = pad2(Number(dateMatch[2]));
  const dd = pad2(Number(dateMatch[3]));

  let resolvedStart = startTime;
  let resolvedEnd = endTime;
  if (resolvedStart.trim() === '' || resolvedEnd.trim() === '') {
    const inlineRange = /(\d{1,2}:\d{2})\s*[~\-–—至]\s*(\d{1,2}:\d{2})/.exec(normalizedDate);
    if (inlineRange !== null) {
      if (resolvedStart.trim() === '') {
        resolvedStart = inlineRange[1];
      }
      if (resolvedEnd.trim() === '') {
        resolvedEnd = inlineRange[2];
      }
    }
  }

  const startMatch = /(\d{1,2}):(\d{2})/.exec(resolvedStart);
  const endMatch = /(\d{1,2}):(\d{2})/.exec(resolvedEnd);
  const sh = startMatch !== null ? pad2(Number(startMatch[1])) : '08';
  const sm = startMatch !== null ? startMatch[2] : '00';
  const eh = endMatch !== null ? pad2(Number(endMatch[1])) : '10';
  const em = endMatch !== null ? endMatch[2] : '00';

  return `${yyyy}-${mm}-${dd} ${sh}:${sm}~${eh}:${em}`;
}

export function parseTongjiExamItems(rawItems: TongjiRawExamItem[]): examAttribute[] {
  const results: examAttribute[] = [];
  for (let i = 0; i < rawItems.length; i++) {
    const raw = rawItems[i];
    const name = (raw.courseName ?? '').trim();
    if (name === '') {
      continue;
    }
    const rangeStr = formatExamRangeString(raw.examDate ?? '', raw.startTime ?? '', raw.endTime ?? '');
    if (rangeStr === '') {
      continue;
    }
    const beginTs = new Date(rangeStr.slice(0, 16)).getTime();
    const endTs = new Date(rangeStr.slice(0, 11) + rangeStr.slice(17, 22)).getTime();
    const infoParts: string[] = [];
    if (raw.seatNo !== undefined && raw.seatNo.trim() !== '') {
      infoParts.push(`座位号：${raw.seatNo.trim()}`);
    }
    if (raw.remark !== undefined && raw.remark.trim() !== '') {
      infoParts.push(raw.remark.trim());
    }
    const exam: examAttribute = {
      id: (raw.courseCode ?? `TJ_EXAM_${i + 1}`).trim(),
      type: (raw.examType ?? '期末考试').trim(),
      name: name,
      date: rangeStr,
      classroom: (raw.roomName ?? '').trim(),
      building: (raw.buildingName ?? '').trim(),
      campus: (raw.campusName ?? '').trim(),
      info: infoParts.join(' · '),
      beginTimeStamp: isNaN(beginTs) ? 0 : beginTs,
      endTimeStamp: isNaN(endTs) ? 0 : endTs,
      importance: 5,
      source: 'online'
    };
    results.push(exam);
  }
  return results;
}

/**
 * 将 Canvas 待办/作业对象数组转换为本地 TodoItem 列表。
 */
export function parseCanvasTodoItems(rawItems: CanvasRawTodoItem[]): TodoItem[] {
  const result: TodoItem[] = [];
  for (let i = 0; i < rawItems.length; i++) {
    const raw = rawItems[i];
    const title = (raw.title ?? '').trim();
    if (title === '') {
      continue;
    }
    const item: TodoItem = {
      type: TodoType.Assignment,
      text: title,
      done: false,
      submitted: false,
      channels: [SubmitChannel.Blackboard],
      priority: DEFAULT_PRIORITY
    };
    if (raw.courseName !== undefined && raw.courseName.trim() !== '') {
      item.course = raw.courseName.trim();
    }
    const descParts: string[] = [];
    if (raw.description !== undefined && raw.description.trim() !== '') {
      descParts.push(raw.description.trim());
    }
    if (raw.htmlUrl !== undefined && raw.htmlUrl.trim() !== '') {
      descParts.push(raw.htmlUrl.trim());
    }
    if (descParts.length > 0) {
      item.description = descParts.join('\n');
    }
    if (raw.dueAt !== undefined && raw.dueAt.trim() !== '') {
      const ts = new Date(raw.dueAt).getTime();
      if (!isNaN(ts) && ts > 0) {
        item.ddl = ts;
      }
    }
    result.push(item);
  }
  return result;
}
