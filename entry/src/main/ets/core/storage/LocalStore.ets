import { fileIo } from '@kit.CoreFileKit';
import {
  AppSettings,
  CanvasAccountMeta,
  CanvasHistoryRecord,
  CourseRecord,
  createDefaultSettings,
  ExamRecord,
  FocusStats,
  FormRegistryItem,
  GpaRecord,
  SemesterConfig,
  TodoRecord
} from '../models/AppModels';
import { resolveTongjiCalendarWeek } from '../tongji/TongjiCalendar';

export interface ScheduleDiskModel {
  semester: SemesterConfig;
  courses: CourseRecord[];
}

export interface BackupSnapshot {
  schemaVersion: number;
  exportedAt: number;
  schedule: ScheduleDiskModel;
  exams: ExamRecord[];
  todos: TodoRecord[];
  gpa: GpaRecord[];
  settings: AppSettings;
}

/**
 * 全新 V2.0.0 原子持久化引擎（位于 context.filesDir/interknot_v2/）。
 * 支持主进程与独立服务卡片进程（EntryFormAbility）安全读盘与实时刷新钩子。
 */
class LocalStore {
  private baseDir: string = '';
  private scheduleHook: (() => void) | null = null;
  private examHook: (() => void) | null = null;
  private todoHook: (() => void) | null = null;

  init(context: Context): void {
    this.baseDir = `${context.filesDir}/interknot_v2`;
    try {
      if (!fileIo.accessSync(this.baseDir)) {
        fileIo.mkdirSync(this.baseDir, true);
      }
    } catch (e) {
      console.error('LocalStore: mkdir failed:', JSON.stringify(e));
    }
  }

  isInitialized(): boolean {
    return this.baseDir !== '';
  }

  getStoreDir(): string {
    return this.baseDir;
  }

  setChangeHooks(onSchedule: () => void, onExam: () => void, onTodo: () => void): void {
    this.scheduleHook = onSchedule;
    this.examHook = onExam;
    this.todoHook = onTodo;
  }

  private filePath(name: string): string {
    return `${this.baseDir}/${name}`;
  }

  private readJson<T>(name: string, fallback: T): T {
    if (this.baseDir === '') {
      return fallback;
    }
    const p = this.filePath(name);
    try {
      if (!fileIo.accessSync(p)) {
        return fallback;
      }
      const raw = fileIo.readTextSync(p);
      if (!raw || raw.trim() === '') {
        return fallback;
      }
      return JSON.parse(raw) as T;
    } catch (_e) {
      return fallback;
    }
  }

  private writeJson<T>(name: string, value: T): void {
    if (this.baseDir === '') {
      return;
    }
    const p = this.filePath(name);
    try {
      if (!fileIo.accessSync(this.baseDir)) {
        fileIo.mkdirSync(this.baseDir, true);
      }
      const f = fileIo.openSync(
        p,
        fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
      );
      fileIo.writeSync(f.fd, JSON.stringify(value));
      fileIo.closeSync(f);
    } catch (e) {
      console.error(`LocalStore: writeJson(${name}) failed:`, JSON.stringify(e));
    }
  }

  loadSchedule(): ScheduleDiskModel {
    const cal = resolveTongjiCalendarWeek(Date.now());
    const fallback: ScheduleDiskModel = {
      semester: {
        name: cal.semesterName,
        sundayBeginMs: cal.sundayBeginMs,
        totalWeeks: cal.totalWeeks
      },
      courses: []
    };
    const loaded = this.readJson<ScheduleDiskModel>('schedule.json', fallback);
    if (!loaded.semester || loaded.semester.sundayBeginMs <= 0) {
      loaded.semester = fallback.semester;
    }
    if (!Array.isArray(loaded.courses)) {
      loaded.courses = [];
    }
    return loaded;
  }

  saveSchedule(model: ScheduleDiskModel): void {
    this.writeJson('schedule.json', model);
    if (this.scheduleHook !== null) {
      try {
        this.scheduleHook();
      } catch (_e) {
        // ignore widget hook failure
      }
    }
  }

  loadExams(): ExamRecord[] {
    const list = this.readJson<ExamRecord[]>('exams.json', []);
    return Array.isArray(list) ? list : [];
  }

  saveExams(exams: ExamRecord[]): void {
    this.writeJson('exams.json', exams);
    if (this.examHook !== null) {
      try {
        this.examHook();
      } catch (_e) {
        // ignore
      }
    }
  }

  loadTodos(): TodoRecord[] {
    const list = this.readJson<TodoRecord[]>('todos.json', []);
    return Array.isArray(list) ? list : [];
  }

  saveTodos(todos: TodoRecord[]): void {
    this.writeJson('todos.json', todos);
    if (this.todoHook !== null) {
      try {
        this.todoHook();
      } catch (_e) {
        // ignore
      }
    }
  }

  loadGpa(): GpaRecord[] {
    const list = this.readJson<GpaRecord[]>('gpa.json', []);
    return Array.isArray(list) ? list : [];
  }

  saveGpa(records: GpaRecord[]): void {
    this.writeJson('gpa.json', records);
  }

  loadCanvasAccountsMeta(): CanvasAccountMeta[] {
    const list = this.readJson<CanvasAccountMeta[]>('canvas_meta.json', []);
    return Array.isArray(list) ? list : [];
  }

  saveCanvasAccountsMeta(list: CanvasAccountMeta[]): void {
    this.writeJson('canvas_meta.json', list);
  }

  loadCanvasHistory(): CanvasHistoryRecord[] {
    const list = this.readJson<CanvasHistoryRecord[]>('canvas_history.json', []);
    return Array.isArray(list) ? list : [];
  }

  saveCanvasHistory(list: CanvasHistoryRecord[]): void {
    this.writeJson('canvas_history.json', list);
  }

  loadSettings(): AppSettings {
    const defaults = createDefaultSettings();
    const raw = this.readJson<Partial<AppSettings>>('settings.json', defaults);
    return {
      nickname: raw.nickname ?? defaults.nickname,
      themeMode: raw.themeMode ?? defaults.themeMode,
      immersionLevel: raw.immersionLevel ?? defaults.immersionLevel,
      particlesEnabled: raw.particlesEnabled ?? defaults.particlesEnabled,
      showCanvasCard: raw.showCanvasCard ?? defaults.showCanvasCard,
      showScheduleCard: raw.showScheduleCard ?? defaults.showScheduleCard,
      showExamCard: raw.showExamCard ?? defaults.showExamCard,
      showTodoCard: raw.showTodoCard ?? defaults.showTodoCard,
      webBackPressHome: raw.webBackPressHome ?? defaults.webBackPressHome,
      lastSeenVersionCode: raw.lastSeenVersionCode ?? defaults.lastSeenVersionCode,
      avatarUri: raw.avatarUri ?? defaults.avatarUri,
      cloudSyncEnabled: raw.cloudSyncEnabled ?? defaults.cloudSyncEnabled,
      cloudLastSyncAt: raw.cloudLastSyncAt ?? defaults.cloudLastSyncAt,
      cloudLastSyncMode: raw.cloudLastSyncMode ?? defaults.cloudLastSyncMode
    };
  }

  saveSettings(settings: AppSettings): void {
    this.writeJson('settings.json', settings);
  }

  loadForms(): FormRegistryItem[] {
    const list = this.readJson<FormRegistryItem[]>('forms.json', []);
    return Array.isArray(list) ? list : [];
  }

  saveForms(list: FormRegistryItem[]): void {
    this.writeJson('forms.json', list);
  }

  loadFocusStats(): FocusStats {
    const d = new Date();
    const key = `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`;
    const fallback: FocusStats = {
      todayKey: key,
      todaySessions: 0,
      todayMinutes: 0,
      totalSessions: 0,
      totalMinutes: 0
    };
    const loaded = this.readJson<FocusStats>('focus_stats.json', fallback);
    if (loaded.todayKey !== key) {
      return {
        todayKey: key,
        todaySessions: 0,
        todayMinutes: 0,
        totalSessions: loaded.totalSessions || 0,
        totalMinutes: loaded.totalMinutes || 0
      };
    }
    return loaded;
  }

  saveFocusStats(stats: FocusStats): void {
    this.writeJson('focus_stats.json', stats);
  }

  exportSnapshot(): BackupSnapshot {
    return {
      schemaVersion: 2,
      exportedAt: Date.now(),
      schedule: this.loadSchedule(),
      exams: this.loadExams(),
      todos: this.loadTodos(),
      gpa: this.loadGpa(),
      settings: this.loadSettings()
    };
  }

  importSnapshot(snap: BackupSnapshot): number {
    let restored = 0;
    if (snap.schedule && Array.isArray(snap.schedule.courses)) {
      this.saveSchedule(snap.schedule);
      restored++;
    }
    if (Array.isArray(snap.exams)) {
      this.saveExams(snap.exams);
      restored++;
    }
    if (Array.isArray(snap.todos)) {
      this.saveTodos(snap.todos);
      restored++;
    }
    if (Array.isArray(snap.gpa)) {
      this.saveGpa(snap.gpa);
      restored++;
    }
    if (snap.settings) {
      this.saveSettings(snap.settings);
      restored++;
    }
    return restored;
  }
}

export default new LocalStore();
