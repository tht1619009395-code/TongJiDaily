import { classAttribute, clampPeriodIndex, commonClassTime } from '../../constants/ScheduleSources';

export interface CourseOverviewSlot {
  lesson: classAttribute;
  dayLabel: string;
  periodLabel: string;
  timeRange: string;
  location: string;
  weeksLabel: string;
  weekCount: number;
}

export interface CourseOverviewGroup {
  key: string;
  name: string;
  teacher: string;
  credits: string;
  color: string;
  allWeeks: number[];
  weeksSummary: string;
  weekCount: number;
  minWeek: number;
  maxWeek: number;
  /** relative to currentWeek: 'active' | 'upcoming' | 'finished' */
  status: 'active' | 'upcoming' | 'finished';
  hasClassThisWeek: boolean;
  slots: CourseOverviewSlot[];
}

const WEEKDAY_NAMES: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

function normalizeWeeks(weeks: number[]): number[] {
  const seen: Set<number> = new Set<number>();
  for (let i = 0; i < weeks.length; i++) {
    const w = Math.trunc(weeks[i]);
    if (w > 0 && w <= 30) {
      seen.add(w);
    }
  }
  const sorted: number[] = Array.from(seen);
  sorted.sort((a: number, b: number): number => a - b);
  return sorted;
}

/**
 * 将离散周数数组格式化为简洁易读的周数表达式：
 * - [1..16] -> "1-16 周"
 * - [1,3,5,7,9] -> "1-9 单周"
 * - [2,4,6,8] -> "2-8 双周"
 * - [1,2,3,5,6,9] -> "1-3、5-6、9 周"
 */
export function formatWeekRanges(weeks: number[]): string {
  const sorted = normalizeWeeks(weeks);
  if (sorted.length === 0) {
    return '未设置周数';
  }
  if (sorted.length === 1) {
    return `第 ${sorted[0]} 周`;
  }

  // 检测纯单周 / 纯双周等差数列（至少 3 周且相邻全差 2）
  if (sorted.length >= 3) {
    let allStep2 = true;
    for (let i = 1; i < sorted.length; i++) {
      if (sorted[i] - sorted[i - 1] !== 2) {
        allStep2 = false;
        break;
      }
    }
    if (allStep2) {
      const parity = sorted[0] % 2 === 1 ? '单周' : '双周';
      return `${sorted[0]}-${sorted[sorted.length - 1]} ${parity}`;
    }
  }

  const segments: string[] = [];
  let start = sorted[0];
  let prev = sorted[0];
  for (let i = 1; i < sorted.length; i++) {
    const curr = sorted[i];
    if (curr === prev + 1) {
      prev = curr;
    } else {
      segments.push(start === prev ? `${start}` : `${start}-${prev}`);
      start = curr;
      prev = curr;
    }
  }
  segments.push(start === prev ? `${start}` : `${start}-${prev}`);
  return `${segments.join('、')} 周`;
}

function daySortWeight(dayOfWeek: number): number {
  return dayOfWeek === 0 ? 7 : dayOfWeek;
}

function buildSlot(lesson: classAttribute): CourseOverviewSlot {
  const dayIdx = (lesson.dayOfWeek >= 0 && lesson.dayOfWeek <= 6) ? lesson.dayOfWeek : 1;
  const span = lesson.timeSpan && lesson.timeSpan.length > 0 ? lesson.timeSpan : [1];
  const pStart = clampPeriodIndex(span[0]);
  const pEnd = clampPeriodIndex(span[span.length - 1]);
  const periodLabel = pStart === pEnd ? `第${pStart}节` : `第${pStart}-${pEnd}节`;
  const timeRange = `${commonClassTime[pStart][0]}-${commonClassTime[pEnd][1]}`;
  const normWeeks = normalizeWeeks(lesson.weekOfTerm ?? []);

  return {
    lesson: lesson,
    dayLabel: WEEKDAY_NAMES[dayIdx],
    periodLabel: periodLabel,
    timeRange: timeRange,
    location: (lesson.location || '').trim(),
    weeksLabel: formatWeekRanges(normWeeks),
    weekCount: normWeeks.length
  };
}

/**
 * 将整个学期的所有课程按课程名归并汇总，输出总周数、学分、上课状态及各时段明细。
 */
export function buildSemesterCourseOverview(
  courses: classAttribute[],
  currentWeek: number,
  displayedWeek: number
): CourseOverviewGroup[] {
  const map: Map<string, classAttribute[]> = new Map<string, classAttribute[]>();
  const order: string[] = [];

  for (let i = 0; i < courses.length; i++) {
    const c = courses[i];
    if (!c) {
      continue;
    }
    const name = (c.name || '').trim() || '未命名课程';
    if (!map.has(name)) {
      map.set(name, []);
      order.push(name);
    }
    map.get(name)?.push(c);
  }

  const groups: CourseOverviewGroup[] = [];
  for (let i = 0; i < order.length; i++) {
    const name = order[i];
    const items = map.get(name) ?? [];
    const teacherSet: Set<string> = new Set<string>();
    const weekSet: Set<number> = new Set<number>();
    let credits = '';
    let color = '#93C5FD';
    const slots: CourseOverviewSlot[] = [];

    for (let j = 0; j < items.length; j++) {
      const item = items[j];
      const t = (item.teacher || '').trim();
      if (t !== '') {
        teacherSet.add(t);
      }
      if (credits === '' && item.credits && item.credits.trim() !== '') {
        credits = item.credits.trim();
      }
      if (j === 0 && item.color && item.color.trim() !== '') {
        color = item.color;
      }
      const wList = normalizeWeeks(item.weekOfTerm ?? []);
      for (let k = 0; k < wList.length; k++) {
        weekSet.add(wList[k]);
      }
      slots.push(buildSlot(item));
    }

    slots.sort((a: CourseOverviewSlot, b: CourseOverviewSlot): number => {
      const dw = daySortWeight(a.lesson.dayOfWeek) - daySortWeight(b.lesson.dayOfWeek);
      if (dw !== 0) {
        return dw;
      }
      const sa = a.lesson.timeSpan.length > 0 ? a.lesson.timeSpan[0] : 0;
      const sb = b.lesson.timeSpan.length > 0 ? b.lesson.timeSpan[0] : 0;
      return sa - sb;
    });

    const allWeeks = Array.from(weekSet);
    allWeeks.sort((a: number, b: number): number => a - b);
    const minWeek = allWeeks.length > 0 ? allWeeks[0] : 0;
    const maxWeek = allWeeks.length > 0 ? allWeeks[allWeeks.length - 1] : 0;

    let status: 'active' | 'upcoming' | 'finished' = 'active';
    if (allWeeks.length > 0 && currentWeek > 0) {
      if (currentWeek > maxWeek) {
        status = 'finished';
      } else if (currentWeek < minWeek) {
        status = 'upcoming';
      } else {
        status = 'active';
      }
    }

    groups.push({
      key: `${name}_${i}`,
      name: name,
      teacher: Array.from(teacherSet).join(' / '),
      credits: credits,
      color: color,
      allWeeks: allWeeks,
      weeksSummary: formatWeekRanges(allWeeks),
      weekCount: allWeeks.length,
      minWeek: minWeek,
      maxWeek: maxWeek,
      status: status,
      hasClassThisWeek: weekSet.has(displayedWeek),
      slots: slots
    });
  }

  groups.sort((a: CourseOverviewGroup, b: CourseOverviewGroup): number => {
    const rank = (g: CourseOverviewGroup): number => {
      if (g.hasClassThisWeek) {
        return 0;
      }
      if (g.status === 'active') {
        return 1;
      }
      if (g.status === 'upcoming') {
        return 2;
      }
      return 3;
    };
    const rDiff = rank(a) - rank(b);
    if (rDiff !== 0) {
      return rDiff;
    }
    if (a.minWeek !== b.minWeek) {
      return a.minWeek - b.minWeek;
    }
    return a.name.localeCompare(b.name);
  });

  return groups;
}
