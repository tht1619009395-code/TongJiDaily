import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { calendarManager } from '@kit.CalendarKit';
import { CourseRecord, ExamRecord, SemesterConfig } from '../models/AppModels';
import { clampPeriod, getBellSlot } from '../tongji/TongjiCalendar';

const DAY_MS: number = 24 * 60 * 60 * 1000;
const CALENDAR_PREFIX: string = '[同济绳网] ';

async function ensureCalendarPermissions(context: common.UIAbilityContext): Promise<boolean> {
  const perms: Permissions[] = ['ohos.permission.READ_CALENDAR', 'ohos.permission.WRITE_CALENDAR'];
  try {
    const atManager = abilityAccessCtrl.createAtManager();
    const res = await atManager.requestPermissionsFromUser(context, perms);
    return res.authResults.every((code: number) => code === 0);
  } catch (_e) {
    return false;
  }
}

export async function syncCoursesToCalendar(
  context: common.UIAbilityContext,
  semester: SemesterConfig,
  courses: CourseRecord[]
): Promise<number> {
  const granted = await ensureCalendarPermissions(context);
  if (!granted) {
    return -1;
  }
  try {
    const mgr = calendarManager.getCalendarManager(context);
    const cal = await mgr.getCalendar();
    let count = 0;

    for (let i = 0; i < courses.length; i++) {
      const c = courses[i];
      if (c.periods.length === 0 || c.weeks.length === 0) {
        continue;
      }
      const sortedP = c.periods.slice().sort((a, b) => a - b);
      const startSlot = getBellSlot(clampPeriod(sortedP[0]));
      const endSlot = getBellSlot(clampPeriod(sortedP[sortedP.length - 1]));

      // sundayBeginMs 对齐到第 1 周周一（周一=1..周六=6, 周日=0 属于同一教学周第 7 天）
      const monday1Ms = new Date(semester.sundayBeginMs).getDay() === 0
        ? semester.sundayBeginMs + DAY_MS
        : semester.sundayBeginMs;
      const dayOffsetFromMon = c.dayOfWeek === 0 ? 6 : (c.dayOfWeek - 1);

      for (let wIdx = 0; wIdx < c.weeks.length; wIdx++) {
        const w = c.weeks[wIdx];
        const dayMs = monday1Ms + ((w - 1) * 7 + dayOffsetFromMon) * DAY_MS;
        const event: calendarManager.Event = {
          type: calendarManager.EventType.NORMAL,
          title: `${CALENDAR_PREFIX}${c.name}`,
          location: { location: c.location },
          description: `教师：${c.teacher || '待定'} · 第 ${w} 周`,
          startTime: dayMs + startSlot.startMs,
          endTime: dayMs + endSlot.endMs,
          reminderTime: [15]
        };
        await cal.addEvent(event);
        count++;
      }
    }
    return count;
  } catch (e) {
    console.error('CalendarSync: syncCourses failed:', JSON.stringify(e));
    return -2;
  }
}

export async function syncExamsToCalendar(
  context: common.UIAbilityContext,
  exams: ExamRecord[]
): Promise<number> {
  const granted = await ensureCalendarPermissions(context);
  if (!granted) {
    return -1;
  }
  try {
    const mgr = calendarManager.getCalendarManager(context);
    const cal = await mgr.getCalendar();
    let count = 0;
    for (let i = 0; i < exams.length; i++) {
      const ex = exams[i];
      const event: calendarManager.Event = {
        type: calendarManager.EventType.NORMAL,
        title: `${CALENDAR_PREFIX}考试：${ex.subject}`,
        location: { location: ex.location },
        description: `${ex.examType} · ${ex.timeText}`,
        startTime: ex.startStampMs,
        endTime: ex.endStampMs,
        reminderTime: [60, 15]
      };
      await cal.addEvent(event);
      count++;
    }
    return count;
  } catch (e) {
    console.error('CalendarSync: syncExams failed:', JSON.stringify(e));
    return -2;
  }
}

export async function clearTongjiCalendarEvents(context: common.UIAbilityContext): Promise<number> {
  const granted = await ensureCalendarPermissions(context);
  if (!granted) {
    return -1;
  }
  try {
    const mgr = calendarManager.getCalendarManager(context);
    const cal = await mgr.getCalendar();
    const filter = calendarManager.EventFilter.filterByTitle(CALENDAR_PREFIX);
    const events = await cal.getEvents(filter);
    const ids: number[] = [];
    for (let i = 0; i < events.length; i++) {
      if (events[i].id !== undefined) {
        ids.push(events[i].id!);
      }
    }
    if (ids.length > 0) {
      await cal.deleteEvents(ids);
    }
    return ids.length;
  } catch (e) {
    console.error('CalendarSync: clear failed:', JSON.stringify(e));
    return -2;
  }
}
