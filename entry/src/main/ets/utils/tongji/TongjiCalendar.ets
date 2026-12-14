/**
 * 同济大学官方校历与自动教学周次识别引擎（四平路 / 嘉定 / 沪西 / 沪北通用）。
 * 依据同济大学本科生院与信息公开网发布的各学年校历（第 1-16 周理论教学，第 17-18 周期末考试）：
 * - 2024-2025 第一学期：2024-09-09 开学（18周）；第二学期：2025-02-24 开学（18周）
 * - 2025-2026 第一学期：2025-09-15 开学（18周）；第二学期：2026-03-02 开学（18周）
 * - 2026-2027 第一学期：2026-09-14 开学（18周，2027-01-15 结束）；第二学期：2027-02-22 开学（18周）
 * - 2027-2028 第一学期：2027-09-13 开学（18周）；第二学期：2028-02-21 开学（18周）
 */

export interface TongjiSemesterCalendar {
  name: string;
  /** 第 1 周周一（本地零点 yyyy, mm[1-12], dd） */
  startYear: number;
  startMonth: number;
  startDay: number;
  teachingWeeks: number;
  totalWeeks: number;
}

export interface TongjiCalendarStatus {
  inSemester: boolean;
  semesterName: string;
  /** 当前第几周（1..totalWeeks）；假期时为 0 */
  currentWeek: number;
  totalWeeks: number;
  teachingWeeks: number;
  isExamWeek: boolean;
  /** 假期名称：'寒假' | '暑假' | '' */
  vacationName: string;
  /** 学期内距结课天数，或假期内距下学期开学天数 */
  daysRemaining: number;
  /** 进度百分比 0..100 */
  progressPercent: number;
  /** 供 ScheduleManager / 课表页使用的第 1 周周日 00:00 时间戳 */
  sundayBeginTime: number;
  /** 首页顶部简短周次文案（如「第 14 周」「第 17 周 · 考试周」「寒假中」） */
  shortLabel: string;
  /** 学期进度卡详细文案 */
  detailLabel: string;
}

const DAY_MS = 24 * 60 * 60 * 1000;

export const TONGJI_SEMESTERS: TongjiSemesterCalendar[] = [
  { name: '2024-2025学年第一学期', startYear: 2024, startMonth: 9, startDay: 9, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2024-2025学年第二学期', startYear: 2025, startMonth: 2, startDay: 24, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2025-2026学年第一学期', startYear: 2025, startMonth: 9, startDay: 15, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2025-2026学年第二学期', startYear: 2026, startMonth: 3, startDay: 2, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2026-2027学年第一学期', startYear: 2026, startMonth: 9, startDay: 14, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2026-2027学年第二学期', startYear: 2027, startMonth: 2, startDay: 22, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2027-2028学年第一学期', startYear: 2027, startMonth: 9, startDay: 13, teachingWeeks: 16, totalWeeks: 18 },
  { name: '2027-2028学年第二学期', startYear: 2028, startMonth: 2, startDay: 21, teachingWeeks: 16, totalWeeks: 18 }
];

function localDateStartMs(year: number, month1Based: number, day: number): number {
  return new Date(year, month1Based - 1, day, 0, 0, 0, 0).getTime();
}

function normalizeToLocalMidnight(ms: number): number {
  const d = new Date(ms);
  return new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, 0, 0, 0).getTime();
}

function fallbackSemesterForDate(nowMs: number): TongjiSemesterCalendar {
  const d = new Date(nowMs);
  const y = d.getFullYear();
  const m = d.getMonth() + 1;
  if (m >= 8) {
    // 9 月第二个周一
    const sep1 = new Date(y, 8, 1);
    const offsetToFirstMon = (8 - sep1.getDay()) % 7;
    const secondMon = 1 + offsetToFirstMon + 7;
    return {
      name: `${y}-${y + 1}学年第一学期`,
      startYear: y,
      startMonth: 9,
      startDay: secondMon,
      teachingWeeks: 16,
      totalWeeks: 18
    };
  }
  // 2 月最后一个周一
  const feb22 = new Date(y, 1, 22);
  const offsetMon = (8 - feb22.getDay()) % 7;
  return {
    name: `${y - 1}-${y}学年第二学期`,
    startYear: y,
    startMonth: 2,
    startDay: 22 + offsetMon,
    teachingWeeks: 16,
    totalWeeks: 18
  };
}

/**
 * 依据同济大学官方校历自动识别给定时间点所属学期与教学周次（周一至周日为同一教学周）。
 */
export function resolveTongjiCalendarWeek(nowMs: number): TongjiCalendarStatus {
  const todayMs = normalizeToLocalMidnight(nowMs);
  const todayMonth = new Date(todayMs).getMonth() + 1;

  // 1. 优先精确命中内置官方校历学期
  for (let i = 0; i < TONGJI_SEMESTERS.length; i++) {
    const sem = TONGJI_SEMESTERS[i];
    const startMonMs = localDateStartMs(sem.startYear, sem.startMonth, sem.startDay);
    const diffDays = Math.round((todayMs - startMonMs) / DAY_MS);
    const totalDays = sem.totalWeeks * 7;

    if (diffDays >= 0 && diffDays < totalDays) {
      const week = Math.floor(diffDays / 7) + 1;
      const isExam = week > sem.teachingWeeks;
      // 学期正式结束于最后一周周五（totalWeeks * 7 - 3）
      const officialEndDiff = totalDays - 3;
      const daysLeft = Math.max(0, officialEndDiff - diffDays);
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
        sundayBeginTime: startMonMs - DAY_MS,
        shortLabel: shortLabel,
        detailLabel: detailLabel
      };
    }
  }

  // 2. 命中寒暑假：寻找最近即将开始的下一学期
  for (let i = 0; i < TONGJI_SEMESTERS.length; i++) {
    const sem = TONGJI_SEMESTERS[i];
    const startMonMs = localDateStartMs(sem.startYear, sem.startMonth, sem.startDay);
    if (todayMs < startMonMs) {
      const daysUntil = Math.max(1, Math.round((startMonMs - todayMs) / DAY_MS));
      const vacName = (todayMonth >= 1 && todayMonth <= 3) ? '寒假' : '暑假';
      return {
        inSemester: false,
        semesterName: sem.name,
        currentWeek: 0,
        totalWeeks: sem.totalWeeks,
        teachingWeeks: sem.teachingWeeks,
        isExamWeek: false,
        vacationName: vacName,
        daysRemaining: daysUntil,
        progressPercent: 0,
        sundayBeginTime: startMonMs - DAY_MS,
        shortLabel: `${vacName}中`,
        detailLabel: `${vacName}中 · 距 ${sem.name} 开学还有 ${daysUntil} 天`
      };
    }
  }

  // 3. 远期年份自动推算兜底
  const fb = fallbackSemesterForDate(todayMs);
  const fbStartMs = localDateStartMs(fb.startYear, fb.startMonth, fb.startDay);
  const diffDays = Math.round((todayMs - fbStartMs) / DAY_MS);
  if (diffDays >= 0 && diffDays < fb.totalWeeks * 7) {
    const week = Math.floor(diffDays / 7) + 1;
    const isExam = week > fb.teachingWeeks;
    const daysLeft = Math.max(0, fb.totalWeeks * 7 - 3 - diffDays);
    return {
      inSemester: true,
      semesterName: fb.name,
      currentWeek: week,
      totalWeeks: fb.totalWeeks,
      teachingWeeks: fb.teachingWeeks,
      isExamWeek: isExam,
      vacationName: '',
      daysRemaining: daysLeft,
      progressPercent: Math.max(1, Math.min(100, Math.round((week / fb.totalWeeks) * 100))),
      sundayBeginTime: fbStartMs - DAY_MS,
      shortLabel: isExam ? `第 ${week} 周 · 考试周` : `第 ${week} 周`,
      detailLabel: `${fb.name} · 第 ${week}/${fb.totalWeeks} 周`
    };
  }
  const vacName = (todayMonth >= 1 && todayMonth <= 3) ? '寒假' : '暑假';
  return {
    inSemester: false,
    semesterName: fb.name,
    currentWeek: 0,
    totalWeeks: fb.totalWeeks,
    teachingWeeks: fb.teachingWeeks,
    isExamWeek: false,
    vacationName: vacName,
    daysRemaining: Math.max(0, Math.round((fbStartMs - todayMs) / DAY_MS)),
    progressPercent: 0,
    sundayBeginTime: fbStartMs - DAY_MS,
    shortLabel: `${vacName}中`,
    detailLabel: `${fb.name} · ${vacName}中`
  };
}

/**
 * 依据自定义学期开始时间戳计算“周一为每周起点”的准确教学周次（1-based）。
 * 若传入的是周日 00:00（ScheduleManager 格式），自动对齐到次日周一后计算。
 */
export function computeWeekFromBeginTime(nowMs: number, beginTimeMs: number): number {
  const beginDate = new Date(normalizeToLocalMidnight(beginTimeMs));
  // ScheduleManager 以第 1 周前一天（周日）为 beginTime，对齐到第 1 周周一
  const mondayStartMs = beginDate.getDay() === 0
    ? beginDate.getTime() + DAY_MS
    : beginDate.getTime();
  const todayMs = normalizeToLocalMidnight(nowMs);
  const diffDays = Math.round((todayMs - mondayStartMs) / DAY_MS);
  if (diffDays < 0) {
    return 0;
  }
  return Math.floor(diffDays / 7) + 1;
}
