import { CourseRecord } from '../models/AppModels';

/**
 * 同济大学现行 11 节次作息时间表（四平/嘉定/沪西/沪北通用，08:00–20:55）
 * 与 2024–2028 官方校历教学周识别引擎（100% 自研）。
 */
export interface BellSlot {
  period: number;
  start: string;
  end: string;
  section: string;
  startMs: number;
  endMs: number;
}

export const PERIOD_COUNT: number = 11;
const DAY_MS: number = 24 * 60 * 60 * 1000;

export const TONGJI_BELL_SLOTS: BellSlot[] = [
  { period: 1, start: '08:00', end: '08:45', section: '上午', startMs: 28800000, endMs: 31500000 },
  { period: 2, start: '08:50', end: '09:35', section: '上午', startMs: 31800000, endMs: 34500000 },
  { period: 3, start: '10:00', end: '10:45', section: '上午', startMs: 36000000, endMs: 38700000 },
  { period: 4, start: '10:50', end: '11:35', section: '上午', startMs: 39000000, endMs: 41700000 },
  { period: 5, start: '13:30', end: '14:15', section: '下午', startMs: 48600000, endMs: 51300000 },
  { period: 6, start: '14:20', end: '15:05', section: '下午', startMs: 51600000, endMs: 54300000 },
  { period: 7, start: '15:30', end: '16:15', section: '下午', startMs: 55800000, endMs: 58500000 },
  { period: 8, start: '16:20', end: '17:05', section: '下午', startMs: 58800000, endMs: 61500000 },
  { period: 9, start: '18:30', end: '19:15', section: '晚上', startMs: 66600000, endMs: 69300000 },
  { period: 10, start: '19:20', end: '20:05', section: '晚上', startMs: 69600000, endMs: 72300000 },
  { period: 11, start: '20:10', end: '20:55', section: '晚上', startMs: 72600000, endMs: 75300000 }
];

export const WEEKDAY_NAMES: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

export function clampPeriod(period: number): number {
  if (period < 1) {
    return 1;
  }
  if (period > PERIOD_COUNT) {
    return PERIOD_COUNT;
  }
  return Math.floor(period);
}

export function getBellSlot(period: number): BellSlot {
  return TONGJI_BELL_SLOTS[clampPeriod(period) - 1];
}

export function formatPeriodsRange(periods: number[]): string {
  if (!periods || periods.length === 0) {
    return '';
  }
  const sorted = periods.slice().sort((a, b) => a - b);
  const start = clampPeriod(sorted[0]);
  const end = clampPeriod(sorted[sorted.length - 1]);
  return `${getBellSlot(start).start}-${getBellSlot(end).end}`;
}

export function formatPeriodsLabel(periods: number[]): string {
  if (!periods || periods.length === 0) {
    return '';
  }
  const sorted = periods.slice().sort((a, b) => a - b);
  const start = clampPeriod(sorted[0]);
  const end = clampPeriod(sorted[sorted.length - 1]);
  return start === end ? `第${start}节` : `${start}-${end}节`;
}

export interface SemesterCalendarEntry {
  name: string;
  startYear: number;
  startMonth: number;
  startDay: number;
  teachingWeeks: number;
  totalWeeks: number;
}

export interface CalendarWeekStatus {
  inSemester: boolean;
  semesterName: string;
  currentWeek: number;
  totalWeeks: number;
  teachingWeeks: number;
  isExamWeek: boolean;
  vacationName: string;
  daysRemaining: number;
  progressPercent: number;
  sundayBeginMs: number;
  shortLabel: string;
  detailLabel: string;
}

export const TONGJI_CALENDAR_TABLE: SemesterCalendarEntry[] = [
  { name: '2024-2025学年第一学期', startYear: 2024, startMonth: 9, startDay: 9, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2024-2025学年第二学期', startYear: 2025, startMonth: 2, startDay: 24, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2025-2026学年第一学期', startYear: 2025, startMonth: 9, startDay: 15, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2025-2026学年第二学期', startYear: 2026, startMonth: 3, startDay: 2, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2026-2027学年第一学期', startYear: 2026, startMonth: 9, startDay: 14, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2026-2027学年第二学期', startYear: 2027, startMonth: 2, startDay: 22, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2027-2028学年第一学期', startYear: 2027, startMonth: 9, startDay: 13, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2027-2028学年第二学期', startYear: 2028, startMonth: 2, startDay: 21, teachingWeeks: 16, totalWeeks: 18 }
];

function localMidnight(year: number, month1: number, day: number): number {
  return new Date(year, month1 - 1, day, 0, 0, 0, 0).getTime();
}

function normalizeMidnight(ms: number): number {
  const d = new Date(ms);
  return new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, 0, 0, 0).getTime();
}

export function resolveTongjiCalendarWeek(nowMs: number = Date.now()): CalendarWeekStatus {
  const todayMs = normalizeMidnight(nowMs);
  const month = new Date(todayMs).getMonth() + 1;

  for (let i = 0; i < TONGJI_CALENDAR_TABLE.length; i++) {
    const sem = TONGJI_CALENDAR_TABLE[i];
    const startMon = localMidnight(sem.startYear, sem.startMonth, sem.startDay);
    const diffDays = Math.round((todayMs - startMon) / DAY_MS);
    const totalDays = sem.totalWeeks * 7;
    if (diffDays >= 0 && diffDays < totalDays) {
      const week = Math.floor(diffDays / 7) + 1;
      const isExam = week > sem.teachingWeeks;
      const daysLeft = Math.max(0, totalDays - 3 - diffDays);
      const pct = Math.max(1, Math.min(100, Math.round((week / sem.totalWeeks) * 100)));
      const shortLabel = isExam ? `第 ${week} 周 · 考试周` : `第 ${week} 周`;
      const detailLabel = isExam
        ? `${sem.name} · 第 ${week}/${sem.totalWeeks} 周（期末考试周）`
        : `${sem.name} · 第 ${week}/${sem.totalWeeks} 周 · 距放假约 ${daysLeft} 天`;
      return {
        inSemester: true,
        semesterName: sem.name,
        currentWeek: week,
        totalWeeks: sem.totalWeeks,
        teachingWeeks: sem.teachingWeeks,
        isExamWeek: isExam,
        vacationName: '',
        daysRemaining: daysLeft,
        progressPercent: pct,
        sundayBeginMs: startMon - DAY_MS,
        shortLabel: shortLabel,
        detailLabel: detailLabel
      };
    }
  }

  for (let i = 0; i < TONGJI_CALENDAR_TABLE.length; i++) {
    const sem = TONGJI_CALENDAR_TABLE[i];
    const startMon = localMidnight(sem.startYear, sem.startMonth, sem.startDay);
    if (todayMs < startMon) {
      const daysUntil = Math.max(1, Math.round((startMon - todayMs) / DAY_MS));
      const vac = (month >= 1 && month <= 3) ? '寒假' : '暑假';
      return {
        inSemester: false,
        semesterName: sem.name,
        currentWeek: 0,
        totalWeeks: sem.totalWeeks,
        teachingWeeks: sem.teachingWeeks,
        isExamWeek: false,
        vacationName: vac,
        daysRemaining: daysUntil,
        progressPercent: 0,
        sundayBeginMs: startMon - DAY_MS,
        shortLabel: `${vac}中`,
        detailLabel: `${vac}中 · 距 ${sem.name} 开学还有 ${daysUntil} 天`
      };
    }
  }

  const last = TONGJI_CALENDAR_TABLE[TONGJI_CALENDAR_TABLE.length - 1];
  const vac = (month >= 1 && month <= 3) ? '寒假' : '暑假';
  return {
    inSemester: false,
    semesterName: last.name,
    currentWeek: 0,
    totalWeeks: last.totalWeeks,
    teachingWeeks: last.teachingWeeks,
    isExamWeek: false,
    vacationName: vac,
    daysRemaining: 0,
    progressPercent: 0,
    sundayBeginMs: localMidnight(last.startYear, last.startMonth, last.startDay) - DAY_MS,
    shortLabel: `${vac}中`,
    detailLabel: `${last.name} · ${vac}中`
  };
}

/** 周一为每周首日，计算给定时间戳属于第几周（1-based；开学前返回 0） */
export function computeWeekIndex(targetMs: number, sundayBeginMs: number): number {
  const baseDate = new Date(normalizeMidnight(sundayBeginMs));
  const mondayStart = baseDate.getDay() === 0
    ? baseDate.getTime() + DAY_MS
    : baseDate.getTime();
  const targetMidnight = normalizeMidnight(targetMs);
  const diffDays = Math.round((targetMidnight - mondayStart) / DAY_MS);
  if (diffDays < 0) {
    return 0;
  }
  return Math.floor(diffDays / 7) + 1;
}

/** 解析周数表达式（如 "1-16周" / "1-15单周" / "2-16双周" / "1-4,8-12周"） */
export function parseWeekExpression(expr: string): number[] {
  const clean = (expr || '').replace(/第|周|\s+/g, '');
  if (clean === '') {
    return [];
  }
  const set: Set<number> = new Set();
  const parts = clean.split(/[,，、;；]/);
  for (let i = 0; i < parts.length; i++) {
    let seg = parts[i];
    if (seg === '') {
      continue;
    }
    const isOdd = seg.includes('单');
    const isEven = seg.includes('双');
    seg = seg.replace(/[单双()（）]/g, '');
    if (seg.includes('-')) {
      const bounds = seg.split('-');
      const a = Number.parseInt(bounds[0], 10);
      const b = Number.parseInt(bounds[1], 10);
      if (!Number.isNaN(a) && !Number.isNaN(b) && a > 0 && b >= a) {
        for (let w = a; w <= Math.min(20, b); w++) {
          if (isOdd && w % 2 === 0) {
            continue;
          }
          if (isEven && w % 2 !== 0) {
            continue;
          }
          set.add(w);
        }
      }
    } else {
      const single = Number.parseInt(seg, 10);
      if (!Number.isNaN(single) && single >= 1 && single <= 20) {
        set.add(single);
      }
    }
  }
  const arr: number[] = [];
  set.forEach((v: number) => arr.push(v));
  arr.sort((a, b) => a - b);
  return arr;
}

/** 将周次数组压缩为易读文案（如 "1-16 周" / "1-9 单周" / "2-8 双周"） */
export function formatWeekRanges(weeks: number[]): string {
  if (!weeks || weeks.length === 0) {
    return '';
  }
  const uniq: number[] = [];
  const sorted = weeks.slice().sort((a, b) => a - b);
  for (let i = 0; i < sorted.length; i++) {
    if (i === 0 || sorted[i] !== sorted[i - 1]) {
      uniq.push(sorted[i]);
    }
  }
  if (uniq.length === 1) {
    return `第 ${uniq[0]} 周`;
  }
  let allStep2 = uniq.length >= 3;
  for (let i = 1; i < uniq.length; i++) {
    if (uniq[i] - uniq[i - 1] !== 2) {
      allStep2 = false;
      break;
    }
  }
  if (allStep2) {
    const tag = uniq[0] % 2 === 1 ? '单周' : '双周';
    return `${uniq[0]}-${uniq[uniq.length - 1]} ${tag}`;
  }
  const segs: string[] = [];
  let start = uniq[0];
  let prev = uniq[0];
  for (let i = 1; i < uniq.length; i++) {
    if (uniq[i] === prev + 1) {
      prev = uniq[i];
    } else {
      segs.push(start === prev ? `${start}` : `${start}-${prev}`);
      start = uniq[i];
      prev = uniq[i];
    }
  }
  segs.push(start === prev ? `${start}` : `${start}-${prev}`);
  return `${segs.join('、')} 周`;
}

export interface CourseOverviewSlot {
  dayLabel: string;
  periodsLabel: string;
  timeRange: string;
  location: string;
  weeksText: string;
}

export interface CourseOverviewGroup {
  name: string;
  teacher: string;
  credits: string;
  colorHex: string;
  weeksSummary: string;
  firstWeek: number;
  hasClassThisWeek: boolean;
  status: 'active' | 'upcoming' | 'finished';
  slots: CourseOverviewSlot[];
}

export function buildCourseOverview(courses: CourseRecord[], currentWeek: number): CourseOverviewGroup[] {
  const grouped: Map<string, CourseRecord[]> = new Map();
  for (let i = 0; i < courses.length; i++) {
    const c = courses[i];
    const existing = grouped.get(c.name);
    if (existing) {
      existing.push(c);
    } else {
      grouped.set(c.name, [c]);
    }
  }

  const out: CourseOverviewGroup[] = [];
  grouped.forEach((items: CourseRecord[], name: string) => {
    const allWeeks: number[] = [];
    const slots: CourseOverviewSlot[] = [];
    let teacher = '';
    let credits = '';
    let colorHex = '#93C5FD';

    for (let i = 0; i < items.length; i++) {
      const it = items[i];
      if (teacher === '' && it.teacher !== '') {
        teacher = it.teacher;
      }
      if (credits === '' && it.credits !== '') {
        credits = it.credits;
      }
      if (i === 0 && it.colorHex !== '') {
        colorHex = it.colorHex;
      }
      for (let k = 0; k < it.weeks.length; k++) {
        allWeeks.push(it.weeks[k]);
      }
      slots.push({
        dayLabel: WEEKDAY_NAMES[it.dayOfWeek % 7] ?? '周一',
        periodsLabel: formatPeriodsLabel(it.periods),
        timeRange: formatPeriodsRange(it.periods),
        location: it.location || '地点待定',
        weeksText: formatWeekRanges(it.weeks)
      });
    }

    const sortedWeeks = allWeeks.slice().sort((a, b) => a - b);
    const firstW = sortedWeeks.length > 0 ? sortedWeeks[0] : 1;
    const lastW = sortedWeeks.length > 0 ? sortedWeeks[sortedWeeks.length - 1] : 1;
    const hasThisWeek = currentWeek > 0 && sortedWeeks.includes(currentWeek);
    let status: 'active' | 'upcoming' | 'finished' = 'active';
    if (currentWeek > 0) {
      if (lastW < currentWeek) {
        status = 'finished';
      } else if (firstW > currentWeek) {
        status = 'upcoming';
      }
    }

    out.push({
      name: name,
      teacher: teacher,
      credits: credits,
      colorHex: colorHex,
      weeksSummary: formatWeekRanges(sortedWeeks),
      firstWeek: firstW,
      hasClassThisWeek: hasThisWeek,
      status: status,
      slots: slots
    });
  });

  out.sort((a, b) => {
    if (a.hasClassThisWeek !== b.hasClassThisWeek) {
      return a.hasClassThisWeek ? -1 : 1;
    }
    if (a.status !== b.status) {
      if (a.status === 'finished') {
        return 1;
      }
      if (b.status === 'finished') {
        return -1;
      }
    }
    return a.name.localeCompare(b.name);
  });
  return out;
}
