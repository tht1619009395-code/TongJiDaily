import { deviceInfo } from '@kit.BasicServicesKit';
import { fileIo } from '@kit.CoreFileKit';
import { formBindingData, formInfo, formProvider } from '@kit.FormKit';
import { i18n } from '@kit.LocalizationKit';
import * as ScheduleSources from '../constants/ScheduleSources';
import ScheduleManager from './Classes/ScheduleManager';
import * as ScheduleStorage from './ScheduleStorage';
import { computeWeekFromBeginTime, resolveTongjiCalendarWeek } from './tongji/TongjiCalendar';

export const SCHEDULE_FORM_NAME: string = 'class_schedule_daily';
export const EXAM_FORM_NAME: string = 'exam_info';
export const TODO_FORM_NAME: string = 'todo_info';

const DAY_MS: number = 24 * 60 * 60 * 1000;
const WEEKDAY_NAMES: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

/** 课程状态：0=已结束, 1=上课中, 2=下一节, 3=今日待上, 4=明日课程 */
export const COURSE_STATUS_ENDED: number = 0;
export const COURSE_STATUS_IN_SESSION: number = 1;
export const COURSE_STATUS_NEXT: number = 2;
export const COURSE_STATUS_UPCOMING: number = 3;
export const COURSE_STATUS_TOMORROW: number = 4;

export interface ScheduleCardCourseItem {
  name: string;
  location: string;
  teacher: string;
  timeRange: string;
  periodLabel: string;
  color: string;
  status: number;
}

export interface ScheduleCardPayload {
  title: string;
  weekLabel: string;
  todayDateLabel: string;
  tomorrowDateLabel: string;
  todayShortLabel: string;
  tomorrowShortLabel: string;
  todayCourse: ScheduleCardCourseItem[];
  tomorrowCourse: ScheduleCardCourseItem[];
  todayCount: number;
  tomorrowCount: number;
  count: number;
  nextHint: string;
  inSemester: boolean;
  lastRefresh: string;
  formDimension: number;
  activeTab: number;
  isNegativeScreen: boolean;
  currentTime: number;
}

export interface RegisteredFormEntry {
  formId: string;
  formName: string;
  dimension: number;
  location: number;
  activeTab: number;
}

interface FormRegistryFile {
  forms: RegisteredFormEntry[];
}

let registryFilePath: string = '';

export function initFormRegistry(context: Context): void {
  try {
    registryFilePath = `${context.filesDir}/formRegistry.json`;
  } catch (e) {
    console.error('FormCardManager: failed to resolve filesDir:', JSON.stringify(e));
  }
}

function readRegistry(): RegisteredFormEntry[] {
  if (registryFilePath === '') {
    return [];
  }
  try {
    if (!fileIo.accessSync(registryFilePath)) {
      return [];
    }
    const raw = fileIo.readTextSync(registryFilePath);
    const parsed = JSON.parse(raw) as FormRegistryFile;
    if (parsed && Array.isArray(parsed.forms)) {
      return parsed.forms;
    }
  } catch (e) {
    console.error('FormCardManager: failed to read formRegistry:', JSON.stringify(e));
  }
  return [];
}

function writeRegistry(forms: RegisteredFormEntry[]): void {
  if (registryFilePath === '') {
    return;
  }
  try {
    const file = fileIo.openSync(
      registryFilePath,
      fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
    );
    const payload: FormRegistryFile = { forms: forms };
    fileIo.writeSync(file.fd, JSON.stringify(payload));
    fileIo.closeSync(file);
  } catch (e) {
    console.error('FormCardManager: failed to write formRegistry:', JSON.stringify(e));
  }
}

export function upsertFormRecord(
  context: Context,
  formId: string,
  formName: string,
  dimension: number = formInfo.FormDimension.Dimension_2_4,
  location: number = 0
): RegisteredFormEntry {
  initFormRegistry(context);
  const forms = readRegistry();
  const idx = forms.findIndex((item: RegisteredFormEntry) => item.formId === formId);
  const normalizedDim = dimension > 0 ? dimension : formInfo.FormDimension.Dimension_2_4;
  if (idx >= 0) {
    const existing = forms[idx];
    const updated: RegisteredFormEntry = {
      formId: formId,
      formName: formName !== '' ? formName : existing.formName,
      dimension: normalizedDim,
      location: location >= 0 ? location : existing.location,
      activeTab: existing.activeTab
    };
    forms[idx] = updated;
    writeRegistry(forms);
    return updated;
  }
  const created: RegisteredFormEntry = {
    formId: formId,
    formName: formName,
    dimension: normalizedDim,
    location: location >= 0 ? location : 0,
    activeTab: 0
  };
  forms.push(created);
  writeRegistry(forms);
  return created;
}

export function updateFormDimension(context: Context, formId: string, dimension: number): RegisteredFormEntry | undefined {
  initFormRegistry(context);
  const forms = readRegistry();
  const idx = forms.findIndex((item: RegisteredFormEntry) => item.formId === formId);
  if (idx < 0) {
    return undefined;
  }
  forms[idx].dimension = dimension > 0 ? dimension : forms[idx].dimension;
  writeRegistry(forms);
  return forms[idx];
}

export function updateFormLocation(context: Context, formId: string, location: number): RegisteredFormEntry | undefined {
  initFormRegistry(context);
  const forms = readRegistry();
  const idx = forms.findIndex((item: RegisteredFormEntry) => item.formId === formId);
  if (idx < 0) {
    return undefined;
  }
  forms[idx].location = location;
  writeRegistry(forms);
  return forms[idx];
}

export function updateFormActiveTab(context: Context, formId: string, activeTab: number): RegisteredFormEntry | undefined {
  initFormRegistry(context);
  const forms = readRegistry();
  const idx = forms.findIndex((item: RegisteredFormEntry) => item.formId === formId);
  if (idx < 0) {
    return undefined;
  }
  forms[idx].activeTab = activeTab === 1 ? 1 : 0;
  writeRegistry(forms);
  return forms[idx];
}

export function getFormRecord(context: Context, formId: string): RegisteredFormEntry | undefined {
  initFormRegistry(context);
  const forms = readRegistry();
  return forms.find((item: RegisteredFormEntry) => item.formId === formId);
}

export function removeFormRecord(context: Context, formId: string): void {
  initFormRegistry(context);
  const forms = readRegistry().filter((item: RegisteredFormEntry) => item.formId !== formId);
  writeRegistry(forms);
}

/** 兼容 #AARRGGBB / #ARGB / #RRGGBB，返回稳定可用的色值串 */
export function normalizeCardBarColor(color: string): string {
  const trimmed = (color || '').trim();
  if (trimmed.length === 9 && trimmed.startsWith('#')) {
    return `#${trimmed.slice(3)}`;
  }
  if (trimmed.length === 5 && trimmed.startsWith('#')) {
    return `#${trimmed.slice(2)}`;
  }
  if (trimmed.length === 7 && trimmed.startsWith('#')) {
    return trimmed;
  }
  return '#0B4EA2';
}

export function formatPeriodLabel(timeSpan: number[]): string {
  if (!Array.isArray(timeSpan) || timeSpan.length === 0) {
    return '';
  }
  const start = ScheduleSources.clampPeriodIndex(timeSpan[0]);
  const end = ScheduleSources.clampPeriodIndex(timeSpan[timeSpan.length - 1]);
  return start === end ? `第${start}节` : `${start}-${end}节`;
}

export function formatTimeRange(timeSpan: number[]): string {
  if (!Array.isArray(timeSpan) || timeSpan.length === 0) {
    return '';
  }
  const start = ScheduleSources.clampPeriodIndex(timeSpan[0]);
  const end = ScheduleSources.clampPeriodIndex(timeSpan[timeSpan.length - 1]);
  return `${ScheduleSources.commonClassTime[start][0]}-${ScheduleSources.commonClassTime[end][1]}`;
}

export function formatShortRefreshTime(date: Date, is24Hour: boolean): string {
  try {
    return date.toLocaleTimeString('zh-cn', {
      hour: '2-digit',
      minute: '2-digit',
      hourCycle: is24Hour ? 'h23' : 'h12'
    });
  } catch (_e) {
    const hh = date.getHours().toString().padStart(2, '0');
    const mm = date.getMinutes().toString().padStart(2, '0');
    return `${hh}:${mm}`;
  }
}

export interface PureScheduleCardInput {
  nowMs: number;
  termBeginTime: number;
  totalWeekNum: number;
  getCoursesByWeekDay: (week: number, dayOfWeek: number) => ScheduleSources.classAttribute[];
  dimension?: number;
  activeTab?: number;
  location?: number;
  is24Hour?: boolean;
}

/**
 * 纯函数计算今明两天服务卡片数据（供 EntryFormAbility、主应用主动推送与单元测试共用）。
 * 分别按今天零点与明天零点独立求教学周，完整覆盖：
 * - 开学前周日 -> 第 1 周周一
 * - 周日 -> 下周周一
 * - 学期最后一天 -> 明日放假
 * - 进行中 / 下一节 / 已结束课程状态实时识别
 */
export function computeScheduleCardPayload(input: PureScheduleCardInput): ScheduleCardPayload {
  const now = new Date(input.nowMs);
  const todayMidnightMs = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 0, 0, 0, 0).getTime();
  const tomorrowDate = new Date(todayMidnightMs + DAY_MS);
  const tomorrowMidnightMs = tomorrowDate.getTime();
  const dayOffsetMs = input.nowMs - todayMidnightMs;

  const todayWeek = computeWeekFromBeginTime(todayMidnightMs, input.termBeginTime);
  const tomorrowWeek = computeWeekFromBeginTime(tomorrowMidnightMs, input.termBeginTime);
  const maxWeek = input.totalWeekNum;

  const todayInRange = todayWeek > 0 && (maxWeek <= 0 || todayWeek <= maxWeek);
  const tomorrowInRange = tomorrowWeek > 0 && (maxWeek <= 0 || tomorrowWeek <= maxWeek);

  const rawToday: ScheduleSources.classAttribute[] = todayInRange
    ? input.getCoursesByWeekDay(todayWeek, now.getDay()).slice().sort((a, b) => (a.timeSpan[0] ?? 0) - (b.timeSpan[0] ?? 0))
    : [];
  const rawTomorrow: ScheduleSources.classAttribute[] = tomorrowInRange
    ? input.getCoursesByWeekDay(tomorrowWeek, tomorrowDate.getDay()).slice().sort((a, b) => (a.timeSpan[0] ?? 0) - (b.timeSpan[0] ?? 0))
    : [];

  let foundNextToday = false;
  let inSessionCourse: ScheduleCardCourseItem | null = null;
  let nextCourse: ScheduleCardCourseItem | null = null;
  let nextStartText: string = '';

  const todayItems: ScheduleCardCourseItem[] = [];
  for (let i = 0; i < rawToday.length; i++) {
    const course = rawToday[i];
    const startPeriod = ScheduleSources.clampPeriodIndex(course.timeSpan[0] ?? 1);
    const endPeriod = ScheduleSources.clampPeriodIndex(course.timeSpan[course.timeSpan.length - 1] ?? startPeriod);
    const startStamp = ScheduleSources.commonClassStamp[startPeriod][0];
    const endStamp = ScheduleSources.commonClassStamp[endPeriod][1];

    let status = COURSE_STATUS_UPCOMING;
    if (dayOffsetMs > endStamp) {
      status = COURSE_STATUS_ENDED;
    } else if (dayOffsetMs >= startStamp && dayOffsetMs <= endStamp) {
      status = COURSE_STATUS_IN_SESSION;
    } else if (!foundNextToday) {
      status = COURSE_STATUS_NEXT;
      foundNextToday = true;
    }

    const item: ScheduleCardCourseItem = {
      name: course.name,
      location: course.location,
      teacher: course.teacher,
      timeRange: formatTimeRange(course.timeSpan),
      periodLabel: formatPeriodLabel(course.timeSpan),
      color: normalizeCardBarColor(course.color),
      status: status
    };
    if (status === COURSE_STATUS_IN_SESSION && inSessionCourse === null) {
      inSessionCourse = item;
    } else if (status === COURSE_STATUS_NEXT && nextCourse === null) {
      nextCourse = item;
      nextStartText = ScheduleSources.commonClassTime[startPeriod][0];
    }
    todayItems.push(item);
  }

  const tomorrowItems: ScheduleCardCourseItem[] = rawTomorrow.map((course: ScheduleSources.classAttribute): ScheduleCardCourseItem => {
    return {
      name: course.name,
      location: course.location,
      teacher: course.teacher,
      timeRange: formatTimeRange(course.timeSpan),
      periodLabel: formatPeriodLabel(course.timeSpan),
      color: normalizeCardBarColor(course.color),
      status: COURSE_STATUS_TOMORROW
    };
  });

  const cal = resolveTongjiCalendarWeek(input.nowMs);
  let weekLabel = '';
  if (todayInRange) {
    weekLabel = `第${todayWeek}周`;
    if (cal.inSemester && cal.isExamWeek && cal.currentWeek === todayWeek) {
      weekLabel = `第${todayWeek}周 · 考试周`;
    }
  } else if (tomorrowInRange) {
    weekLabel = `明日第${tomorrowWeek}周`;
  } else if (cal.inSemester) {
    weekLabel = cal.shortLabel;
  } else {
    weekLabel = cal.shortLabel || '假期中';
  }

  let nextHint = '';
  if (inSessionCourse !== null) {
    const loc = inSessionCourse.location !== '' ? ` · ${inSessionCourse.location}` : '';
    nextHint = `正在上课：${inSessionCourse.name}${loc}`;
  } else if (nextCourse !== null) {
    const loc = nextCourse.location !== '' ? ` · ${nextCourse.location}` : '';
    nextHint = `下节 ${nextStartText} · ${nextCourse.name}${loc}`;
  } else if (todayItems.length > 0) {
    nextHint = tomorrowItems.length > 0
      ? `今日课程已完，明日有 ${tomorrowItems.length} 节课`
      : '今日课程已全部结束，明日无课';
  } else if (tomorrowItems.length > 0) {
    const first = tomorrowItems[0];
    const startText = first.timeRange.split('-')[0] || '';
    nextHint = `今日无课 · 明日首节 ${startText} ${first.name}`;
  } else if (!todayInRange && !tomorrowInRange) {
    nextHint = cal.detailLabel || '当前非教学周，祝假期愉快';
  } else {
    nextHint = '今明两天均无课，享受自由时光';
  }

  const todayMd = `${now.getMonth() + 1}/${now.getDate()}`;
  const tomorrowMd = `${tomorrowDate.getMonth() + 1}/${tomorrowDate.getDate()}`;
  const todayWd = WEEKDAY_NAMES[now.getDay()];
  const tomorrowWd = WEEKDAY_NAMES[tomorrowDate.getDay()];

  return {
    title: '今明课程',
    weekLabel: weekLabel,
    todayDateLabel: `今日 · ${todayWd} ${todayMd}`,
    tomorrowDateLabel: `明日 · ${tomorrowWd} ${tomorrowMd}`,
    todayShortLabel: `今日 ${todayMd}`,
    tomorrowShortLabel: `明日 ${tomorrowMd}`,
    todayCourse: todayItems,
    tomorrowCourse: tomorrowItems,
    todayCount: todayItems.length,
    tomorrowCount: tomorrowItems.length,
    count: todayItems.length + tomorrowItems.length,
    nextHint: nextHint,
    inSemester: todayInRange || tomorrowInRange,
    lastRefresh: formatShortRefreshTime(now, input.is24Hour ?? true),
    formDimension: input.dimension ?? formInfo.FormDimension.Dimension_2_4,
    activeTab: input.activeTab === 1 ? 1 : 0,
    isNegativeScreen: (input.location ?? 0) === formInfo.FormLocation.NEGATIVE_SCREEN,
    currentTime: input.nowMs
  };
}

export function buildLiveScheduleCardPayload(
  dimension: number = formInfo.FormDimension.Dimension_2_4,
  activeTab: number = 0,
  location: number = 0
): ScheduleCardPayload {
  ScheduleManager.init();
  const semesters = ScheduleManager.semesters;
  const semIndex = ScheduleManager.defaultSemester >= 0 && ScheduleManager.defaultSemester < semesters.length
    ? ScheduleManager.defaultSemester
    : 0;
  const sem = semesters[semIndex];
  let is24Hour: boolean = true;
  try {
    is24Hour = i18n.System.is24HourClock();
  } catch (_e) {
    is24Hour = true;
  }

  return computeScheduleCardPayload({
    nowMs: Date.now(),
    termBeginTime: sem ? sem.beginTime : resolveTongjiCalendarWeek(Date.now()).sundayBeginTime,
    totalWeekNum: sem ? sem.totalWeekNum : 18,
    getCoursesByWeekDay: (week: number, day: number) => ScheduleManager.getDefaultClassByDay(week, day),
    dimension: dimension,
    activeTab: activeTab,
    location: location,
    is24Hour: is24Hour
  });
}

/**
 * 主动刷新所有已添加到桌面及负一屏的「今明课程」服务卡片。
 * 优先通过 API 20+ formProvider.getPublishedRunningFormInfos() 发现全部在运行的卡片（含负一屏），
 * 同时合并本地 formRegistry.json 兜底，兼容 API 18-19。
 */
export async function refreshAllScheduleForms(context?: Context): Promise<void> {
  if (context !== undefined) {
    initFormRegistry(context);
    if (!ScheduleStorage.isReady()) {
      ScheduleStorage.init(context);
    }
  }
  const targetMap: Map<string, RegisteredFormEntry> = new Map();
  const localRecords = readRegistry();
  for (let i = 0; i < localRecords.length; i++) {
    const rec = localRecords[i];
    if (rec.formName === SCHEDULE_FORM_NAME) {
      targetMap.set(rec.formId, rec);
    }
  }

  try {
    if (deviceInfo.sdkApiVersion >= 20) {
      const runningList = await formProvider.getPublishedRunningFormInfos();
      for (let i = 0; i < runningList.length; i++) {
        const info = runningList[i];
        if (info.formName === SCHEDULE_FORM_NAME) {
          const prev = targetMap.get(info.formId);
          targetMap.set(info.formId, {
            formId: info.formId,
            formName: info.formName,
            dimension: info.dimension > 0 ? info.dimension : (prev?.dimension ?? formInfo.FormDimension.Dimension_2_4),
            location: info.formLocation ?? (prev?.location ?? 0),
            activeTab: prev?.activeTab ?? 0
          });
        }
      }
    }
  } catch (_e) {
    // API 18-19 或权限受限时自动回退到本地 registry
  }

  targetMap.forEach((entry: RegisteredFormEntry, formId: string) => {
    const payload = buildLiveScheduleCardPayload(entry.dimension, entry.activeTab, entry.location);
    formProvider.updateForm(formId, formBindingData.createFormBindingData(payload)).catch((err: Error) => {
      console.error(`FormCardManager: updateForm(${formId}) failed: ${JSON.stringify(err)}`);
    });
  });
}
