import { deviceInfo } from '@kit.BasicServicesKit';
import { formBindingData, formInfo, formProvider } from '@kit.FormKit';
import { i18n } from '@kit.LocalizationKit';
import { CourseRecord, ExamRecord, FormRegistryItem, TodoRecord } from '../models/AppModels';
import LocalStore from '../storage/LocalStore';
import {
  clampPeriod,
  computeWeekIndex,
  formatPeriodsLabel,
  formatPeriodsRange,
  getBellSlot,
  resolveTongjiCalendarWeek,
  WEEKDAY_NAMES
} from '../tongji/TongjiCalendar';

export const FORM_NAME_SCHEDULE: string = 'schedule_card';
export const FORM_NAME_EXAM: string = 'exam_card';
export const FORM_NAME_TODO: string = 'todo_card';

const DAY_MS: number = 24 * 60 * 60 * 1000;

export const CARD_STATUS_ENDED: number = 0;
export const CARD_STATUS_ACTIVE: number = 1;
export const CARD_STATUS_NEXT: number = 2;
export const CARD_STATUS_UPCOMING: number = 3;
export const CARD_STATUS_TOMORROW: number = 4;

export interface WidgetCourseItem {
  name: string;
  location: string;
  teacher: string;
  timeRange: string;
  periodLabel: string;
  color: string;
  status: number;
}

export interface ScheduleWidgetPayload {
  title: string;
  weekLabel: string;
  todayDateLabel: string;
  tomorrowDateLabel: string;
  todayShortLabel: string;
  tomorrowShortLabel: string;
  todayCourse: WidgetCourseItem[];
  tomorrowCourse: WidgetCourseItem[];
  todayCount: number;
  tomorrowCount: number;
  nextHint: string;
  lastRefresh: string;
  formDimension: number;
  activeTab: number;
}

export interface WidgetExamItem {
  subject: string;
  location: string;
  timeText: string;
  countdown: string;
  urgent: boolean;
}

export interface ExamWidgetPayload {
  title: string;
  count: number;
  items: WidgetExamItem[];
  lastRefresh: string;
}

export interface WidgetTodoItem {
  title: string;
  subText: string;
  overdue: boolean;
}

export interface TodoWidgetPayload {
  title: string;
  count: number;
  items: WidgetTodoItem[];
  lastRefresh: string;
}

function shortRefreshClock(now: Date): string {
  try {
    return now.toLocaleTimeString('zh-cn', {
      hour: '2-digit',
      minute: '2-digit',
      hourCycle: i18n.System.is24HourClock() ? 'h23' : 'h12'
    });
  } catch (_e) {
    return `${now.getHours().toString().padStart(2, '0')}:${now.getMinutes().toString().padStart(2, '0')}`;
  }
}

export function normalizeHexColor(hex: string): string {
  const s = (hex || '').trim();
  if (s.length === 9 && s.startsWith('#')) {
    return `#${s.slice(3)}`;
  }
  if (s.length === 7 && s.startsWith('#')) {
    return s;
  }
  return '#0B4EA2';
}

export function buildScheduleWidgetPayload(
  dimension: number = formInfo.FormDimension.Dimension_2_4,
  activeTab: number = 0,
  nowMs: number = Date.now()
): ScheduleWidgetPayload {
  const disk = LocalStore.loadSchedule();
  const now = new Date(nowMs);
  const todayMidnight = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 0, 0, 0, 0).getTime();
  const tomorrowDate = new Date(todayMidnight + DAY_MS);
  const dayOffsetMs = nowMs - todayMidnight;

  const todayWeek = computeWeekIndex(todayMidnight, disk.semester.sundayBeginMs);
  const tomorrowWeek = computeWeekIndex(tomorrowDate.getTime(), disk.semester.sundayBeginMs);
  const maxWeek = disk.semester.totalWeeks;

  const todayValid = todayWeek > 0 && (maxWeek <= 0 || todayWeek <= maxWeek);
  const tomorrowValid = tomorrowWeek > 0 && (maxWeek <= 0 || tomorrowWeek <= maxWeek);

  const rawToday: CourseRecord[] = todayValid
    ? disk.courses
      .filter((c: CourseRecord) => c.dayOfWeek === now.getDay() && c.weeks.includes(todayWeek))
      .sort((a: CourseRecord, b: CourseRecord) => (a.periods[0] ?? 1) - (b.periods[0] ?? 1))
    : [];
  const rawTomorrow: CourseRecord[] = tomorrowValid
    ? disk.courses
      .filter((c: CourseRecord) => c.dayOfWeek === tomorrowDate.getDay() && c.weeks.includes(tomorrowWeek))
      .sort((a: CourseRecord, b: CourseRecord) => (a.periods[0] ?? 1) - (b.periods[0] ?? 1))
    : [];

  let foundNext = false;
  let activeCourse: WidgetCourseItem | null = null;
  let nextCourse: WidgetCourseItem | null = null;
  let nextStartStr = '';

  const todayItems: WidgetCourseItem[] = [];
  for (let i = 0; i < rawToday.length; i++) {
    const c = rawToday[i];
    const startP = clampPeriod(c.periods[0] ?? 1);
    const endP = clampPeriod(c.periods[c.periods.length - 1] ?? startP);
    const startSlot = getBellSlot(startP);
    const endSlot = getBellSlot(endP);

    let status = CARD_STATUS_UPCOMING;
    if (dayOffsetMs > endSlot.endMs) {
      status = CARD_STATUS_ENDED;
    } else if (dayOffsetMs >= startSlot.startMs && dayOffsetMs <= endSlot.endMs) {
      status = CARD_STATUS_ACTIVE;
    } else if (!foundNext) {
      status = CARD_STATUS_NEXT;
      foundNext = true;
    }

    const item: WidgetCourseItem = {
      name: c.name,
      location: c.location,
      teacher: c.teacher,
      timeRange: formatPeriodsRange(c.periods),
      periodLabel: formatPeriodsLabel(c.periods),
      color: normalizeHexColor(c.colorHex),
      status: status
    };
    if (status === CARD_STATUS_ACTIVE && activeCourse === null) {
      activeCourse = item;
    } else if (status === CARD_STATUS_NEXT && nextCourse === null) {
      nextCourse = item;
      nextStartStr = startSlot.start;
    }
    todayItems.push(item);
  }

  const tomorrowItems: WidgetCourseItem[] = [];
  for (let i = 0; i < rawTomorrow.length; i++) {
    const c = rawTomorrow[i];
    tomorrowItems.push({
      name: c.name,
      location: c.location,
      teacher: c.teacher,
      timeRange: formatPeriodsRange(c.periods),
      periodLabel: formatPeriodsLabel(c.periods),
      color: normalizeHexColor(c.colorHex),
      status: CARD_STATUS_TOMORROW
    });
  }

  const cal = resolveTongjiCalendarWeek(nowMs);
  let weekLabel = cal.shortLabel;
  if (todayValid) {
    weekLabel = (cal.inSemester && cal.isExamWeek && cal.currentWeek === todayWeek)
      ? `第${todayWeek}周 · 考试周`
      : `第${todayWeek}周`;
  } else if (tomorrowValid) {
    weekLabel = `明日第${tomorrowWeek}周`;
  }

  let nextHint = '';
  if (activeCourse !== null) {
    const loc = activeCourse.location !== '' ? ` · ${activeCourse.location}` : '';
    nextHint = `正在上课：${activeCourse.name}${loc}`;
  } else if (nextCourse !== null) {
    const loc = nextCourse.location !== '' ? ` · ${nextCourse.location}` : '';
    nextHint = `下节 ${nextStartStr} · ${nextCourse.name}${loc}`;
  } else if (todayItems.length > 0) {
    nextHint = tomorrowItems.length > 0
      ? `今日课程已完，明日有 ${tomorrowItems.length} 节课`
      : '今日课程已全部结束，明日无课';
  } else if (tomorrowItems.length > 0) {
    const first = tomorrowItems[0];
    nextHint = `今日无课 · 明日首节 ${first.timeRange.split('-')[0] || ''} ${first.name}`;
  } else {
    nextHint = cal.inSemester ? '今明两天均无课，享受自由时光' : cal.detailLabel;
  }

  const todayMd = `${now.getMonth() + 1}/${now.getDate()}`;
  const tomorrowMd = `${tomorrowDate.getMonth() + 1}/${tomorrowDate.getDate()}`;

  return {
    title: '今明课程',
    weekLabel: weekLabel,
    todayDateLabel: `今日 · ${WEEKDAY_NAMES[now.getDay()]} ${todayMd}`,
    tomorrowDateLabel: `明日 · ${WEEKDAY_NAMES[tomorrowDate.getDay()]} ${tomorrowMd}`,
    todayShortLabel: `今日 ${todayMd}`,
    tomorrowShortLabel: `明日 ${tomorrowMd}`,
    todayCourse: todayItems,
    tomorrowCourse: tomorrowItems,
    todayCount: todayItems.length,
    tomorrowCount: tomorrowItems.length,
    nextHint: nextHint,
    lastRefresh: shortRefreshClock(now),
    formDimension: dimension,
    activeTab: activeTab === 1 ? 1 : 0
  };
}

export function buildExamWidgetPayload(nowMs: number = Date.now()): ExamWidgetPayload {
  const now = new Date(nowMs);
  const exams = LocalStore.loadExams()
    .filter((ex: ExamRecord) => ex.endStampMs >= nowMs)
    .sort((a: ExamRecord, b: ExamRecord) => a.startStampMs - b.startStampMs);

  const items: WidgetExamItem[] = [];
  for (let i = 0; i < Math.min(exams.length, 6); i++) {
    const ex = exams[i];
    const diffMs = ex.startStampMs - nowMs;
    const days = Math.floor(diffMs / DAY_MS);
    const hours = Math.floor((diffMs % DAY_MS) / 3600000);
    const countdown = diffMs <= 0 ? '进行中' : (days > 0 ? `${days}天${hours}时` : `${hours}小时后`);
    items.push({
      subject: ex.subject,
      location: ex.location || '考场待定',
      timeText: ex.timeText,
      countdown: countdown,
      urgent: days < 3
    });
  }
  return {
    title: '考试倒计时',
    count: exams.length,
    items: items,
    lastRefresh: shortRefreshClock(now)
  };
}

export function buildTodoWidgetPayload(nowMs: number = Date.now()): TodoWidgetPayload {
  const now = new Date(nowMs);
  const pending = LocalStore.loadTodos()
    .filter((t: TodoRecord) => !t.completed)
    .sort((a: TodoRecord, b: TodoRecord) => {
      if (a.dueStampMs > 0 && b.dueStampMs > 0) {
        return a.dueStampMs - b.dueStampMs;
      }
      return b.priority - a.priority;
    });

  const items: WidgetTodoItem[] = [];
  for (let i = 0; i < Math.min(pending.length, 6); i++) {
    const t = pending[i];
    const parts: string[] = [];
    if (t.courseName !== '') {
      parts.push(t.courseName);
    }
    if (t.dueText !== '') {
      parts.push(`截止 ${t.dueText}`);
    }
    items.push({
      title: t.title,
      subText: parts.join(' · ') || t.channel,
      overdue: t.dueStampMs > 0 && t.dueStampMs < nowMs
    });
  }
  return {
    title: '待办与作业',
    count: pending.length,
    items: items,
    lastRefresh: shortRefreshClock(now)
  };
}

export function registerForm(formId: string, formName: string, dimension: number, location: number): FormRegistryItem {
  const list = LocalStore.loadForms();
  const idx = list.findIndex((it: FormRegistryItem) => it.formId === formId);
  const dim = dimension > 0 ? dimension : formInfo.FormDimension.Dimension_2_4;
  if (idx >= 0) {
    list[idx].formName = formName || list[idx].formName;
    list[idx].dimension = dim;
    list[idx].location = location;
    LocalStore.saveForms(list);
    return list[idx];
  }
  const item: FormRegistryItem = {
    formId: formId,
    formName: formName,
    dimension: dim,
    location: location,
    activeTab: 0
  };
  list.push(item);
  LocalStore.saveForms(list);
  return item;
}

export function findFormRecord(formId: string): FormRegistryItem | undefined {
  return LocalStore.loadForms().find((it: FormRegistryItem) => it.formId === formId);
}

export function setFormActiveTab(formId: string, tab: number): FormRegistryItem | undefined {
  const list = LocalStore.loadForms();
  const idx = list.findIndex((it: FormRegistryItem) => it.formId === formId);
  if (idx < 0) {
    return undefined;
  }
  list[idx].activeTab = tab === 1 ? 1 : 0;
  LocalStore.saveForms(list);
  return list[idx];
}

export function unregisterForm(formId: string): void {
  const list = LocalStore.loadForms().filter((it: FormRegistryItem) => it.formId !== formId);
  LocalStore.saveForms(list);
}

export async function pushWidgetsUpdate(targetFormName?: string): Promise<void> {
  const targets: Map<string, FormRegistryItem> = new Map();
  const saved = LocalStore.loadForms();
  for (let i = 0; i < saved.length; i++) {
    targets.set(saved[i].formId, saved[i]);
  }
  try {
    if (deviceInfo.sdkApiVersion >= 20) {
      const running = await formProvider.getPublishedRunningFormInfos();
      for (let i = 0; i < running.length; i++) {
        const info = running[i];
        const prev = targets.get(info.formId);
        targets.set(info.formId, {
          formId: info.formId,
          formName: info.formName,
          dimension: info.dimension > 0 ? info.dimension : (prev?.dimension ?? formInfo.FormDimension.Dimension_2_4),
          location: info.formLocation ?? (prev?.location ?? 0),
          activeTab: prev?.activeTab ?? 0
        });
      }
    }
  } catch (_e) {
    // fallback to local forms.json on API 18-19
  }

  targets.forEach((rec: FormRegistryItem, formId: string) => {
    if (targetFormName !== undefined && rec.formName !== targetFormName) {
      return;
    }
    let data: formBindingData.FormBindingData;
    if (rec.formName === FORM_NAME_EXAM) {
      data = formBindingData.createFormBindingData(buildExamWidgetPayload());
    } else if (rec.formName === FORM_NAME_TODO) {
      data = formBindingData.createFormBindingData(buildTodoWidgetPayload());
    } else {
      data = formBindingData.createFormBindingData(buildScheduleWidgetPayload(rec.dimension, rec.activeTab));
    }
    formProvider.updateForm(formId, data).catch((err: Error) => {
      console.error(`FormBridge: updateForm(${formId}) failed: ${JSON.stringify(err)}`);
    });
  });
}
