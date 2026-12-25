import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { display, window } from '@kit.ArkUI';
import {
  APP_VERSION_CODE,
  AppSettings,
  CanvasAccountFull,
  CanvasAccountMeta,
  CanvasHistoryRecord,
  CourseRecord,
  createDefaultSettings,
  ExamRecord,
  FocusStats,
  GpaRecord,
  ImmersionLevelValue,
  SemesterConfig,
  ThemeModeValue,
  TodoRecord
} from '../models/AppModels';
import LocalStore from '../storage/LocalStore';
import SecureVault from '../storage/SecureVault';
import { CalendarWeekStatus, resolveTongjiCalendarWeek } from '../tongji/TongjiCalendar';
import { FORM_NAME_EXAM, FORM_NAME_SCHEDULE, FORM_NAME_TODO, pushWidgetsUpdate } from '../system/FormBridge';

/**
 * HarmonyOS NEXT 原生 ArkUI 状态管理 V2（@ObservedV2 + @Trace）全局响应式状态中心。
 * 精准属性级订阅，彻底消除旧版 V1 全量重绘与 2700 行巨型页面状态耦合。
 */
@ObservedV2
export class AppStateStore {
  @Trace semester: SemesterConfig = { name: '', sundayBeginMs: 0, totalWeeks: 18 };
  @Trace courses: CourseRecord[] = [];
  @Trace exams: ExamRecord[] = [];
  @Trace todos: TodoRecord[] = [];
  @Trace gpaList: GpaRecord[] = [];
  @Trace canvasAccounts: CanvasAccountMeta[] = [];
  @Trace canvasHistory: CanvasHistoryRecord[] = [];
  @Trace settings: AppSettings = createDefaultSettings();
  @Trace calendar: CalendarWeekStatus = resolveTongjiCalendarWeek(Date.now());
  @Trace studentId: string = '';
  @Trace isDark: boolean = false;
  @Trace tickStamp: number = Date.now();
  @Trace topInsetVp: number = 44;
  @Trace bottomInsetVp: number = 28;
  @Trace focusStats: FocusStats = {
    todayKey: '',
    todaySessions: 0,
    todayMinutes: 0,
    totalSessions: 0,
    totalMinutes: 0
  };

  private uiContext: common.UIAbilityContext | null = null;
  private mainWindow: window.Window | null = null;

  init(context: common.UIAbilityContext): void {
    this.uiContext = context;
    LocalStore.init(context);
    SecureVault.init(context);
    LocalStore.setChangeHooks(
      () => { pushWidgetsUpdate(FORM_NAME_SCHEDULE); },
      () => { pushWidgetsUpdate(FORM_NAME_EXAM); },
      () => { pushWidgetsUpdate(FORM_NAME_TODO); }
    );
    this.reloadAll();
    this.applyColorMode(this.settings.themeMode);
  }

  getHostContext(): common.UIAbilityContext | null {
    return this.uiContext;
  }

  bindWindow(win: window.Window): void {
    this.mainWindow = win;
    try {
      win.setWindowLayoutFullScreen(true).then(() => {
        this.refreshAvoidAreas(win);
      }).catch(() => {});
      this.refreshAvoidAreas(win);
      win.on('avoidAreaChange', () => {
        this.refreshAvoidAreas(win);
      });
      this.syncSystemBarColors();
    } catch (_e) { /* ignore */ }
  }

  refreshInsetsNow(): void {
    if (this.mainWindow !== null) {
      this.refreshAvoidAreas(this.mainWindow);
    }
  }

  private refreshAvoidAreas(win: window.Window): void {
    try {
      let density = 3.0;
      try {
        const d = display.getDefaultDisplaySync();
        if (d.densityPixels > 0) {
          density = d.densityPixels;
        }
      } catch (_ed) { /* ignore */ }
      const sysArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const navArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const topPx = sysArea.topRect.height;
      const botPx = navArea.bottomRect.height;
      if (topPx > 0) {
        this.topInsetVp = Math.max(36, Math.ceil(topPx / density));
      }
      if (botPx > 0) {
        this.bottomInsetVp = Math.max(16, Math.ceil(botPx / density));
      }
    } catch (_e) { /* ignore */ }
  }

  syncSystemBarColors(): void {
    if (this.mainWindow === null) {
      return;
    }
    try {
      this.mainWindow.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: this.isDark ? '#F1F5F9' : '#111827',
        navigationBarContentColor: this.isDark ? '#F1F5F9' : '#111827'
      }).catch(() => {});
    } catch (_e) { /* ignore */ }
  }

  reloadAll(): void {
    const sched = LocalStore.loadSchedule();
    this.semester = sched.semester;
    this.courses = sched.courses;
    this.exams = LocalStore.loadExams();
    this.todos = LocalStore.loadTodos();
    this.gpaList = LocalStore.loadGpa();
    this.canvasAccounts = LocalStore.loadCanvasAccountsMeta();
    this.canvasHistory = LocalStore.loadCanvasHistory();
    this.settings = LocalStore.loadSettings();
    this.focusStats = LocalStore.loadFocusStats();
    this.studentId = SecureVault.getUnifiedStudentId();
    this.calendar = resolveTongjiCalendarWeek(Date.now());
    this.tickStamp = Date.now();
  }

  refreshClock(): void {
    this.calendar = resolveTongjiCalendarWeek(Date.now());
    this.tickStamp = Date.now();
  }

  syncSystemDarkMode(colorMode?: ConfigurationConstant.ColorMode): void {
    if (this.settings.themeMode === 1) {
      this.isDark = false;
    } else if (this.settings.themeMode === 2) {
      this.isDark = true;
    } else {
      const mode = colorMode ?? this.uiContext?.config.colorMode;
      this.isDark = mode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    }
    this.syncSystemBarColors();
  }

  applyColorMode(mode: ThemeModeValue): void {
    if (this.uiContext === null) {
      return;
    }
    try {
      const appCtx = this.uiContext.getApplicationContext();
      if (mode === 1) {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
        this.isDark = false;
      } else if (mode === 2) {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
        this.isDark = true;
      } else {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
        this.syncSystemDarkMode();
      }
      this.syncSystemBarColors();
    } catch (_e) {
      // ignore
    }
  }

  updateSettings(patch: Partial<AppSettings>): void {
    const next: AppSettings = {
      nickname: patch.nickname ?? this.settings.nickname,
      themeMode: patch.themeMode ?? this.settings.themeMode,
      immersionLevel: patch.immersionLevel ?? this.settings.immersionLevel,
      particlesEnabled: patch.particlesEnabled ?? this.settings.particlesEnabled,
      showCanvasCard: patch.showCanvasCard ?? this.settings.showCanvasCard,
      showScheduleCard: patch.showScheduleCard ?? this.settings.showScheduleCard,
      showExamCard: patch.showExamCard ?? this.settings.showExamCard,
      showTodoCard: patch.showTodoCard ?? this.settings.showTodoCard,
      webBackPressHome: patch.webBackPressHome ?? this.settings.webBackPressHome,
      lastSeenVersionCode: patch.lastSeenVersionCode ?? this.settings.lastSeenVersionCode,
      avatarUri: patch.avatarUri ?? this.settings.avatarUri,
      cloudSyncEnabled: patch.cloudSyncEnabled ?? this.settings.cloudSyncEnabled,
      cloudLastSyncAt: patch.cloudLastSyncAt ?? this.settings.cloudLastSyncAt,
      cloudLastSyncMode: patch.cloudLastSyncMode ?? this.settings.cloudLastSyncMode
    };
    this.settings = next;
    LocalStore.saveSettings(next);
    if (patch.themeMode !== undefined) {
      this.applyColorMode(patch.themeMode);
    }
  }

  setImmersion(level: ImmersionLevelValue, particles: boolean): void {
    this.updateSettings({ immersionLevel: level, particlesEnabled: particles });
  }

  hasUnseenUpdate(): boolean {
    return this.settings.lastSeenVersionCode !== APP_VERSION_CODE;
  }

  markCurrentVersionSeen(): void {
    if (this.settings.lastSeenVersionCode !== APP_VERSION_CODE) {
      this.updateSettings({ lastSeenVersionCode: APP_VERSION_CODE });
    }
  }

  // === 统一认证凭据 ===
  saveUnifiedAuth(uid: string, pwd: string): void {
    SecureVault.saveUnifiedAuth(uid, pwd);
    this.studentId = uid.trim();
  }

  loadUnifiedPassword(): string {
    return SecureVault.getUnifiedPassword();
  }

  clearUnifiedAuth(): void {
    SecureVault.clearUnifiedAuth();
    this.studentId = '';
  }

  // === 课表 CRUD ===
  upsertCourse(course: CourseRecord): void {
    const next = this.courses.slice();
    const idx = next.findIndex((c: CourseRecord) => c.id === course.id);
    if (idx >= 0) {
      next[idx] = course;
    } else {
      next.push(course);
    }
    this.courses = next;
    LocalStore.saveSchedule({ semester: this.semester, courses: next });
    pushWidgetsUpdate(FORM_NAME_SCHEDULE).catch(() => {});
  }

  replaceCourses(list: CourseRecord[]): void {
    this.courses = list.slice();
    LocalStore.saveSchedule({ semester: this.semester, courses: this.courses });
    pushWidgetsUpdate(FORM_NAME_SCHEDULE).catch(() => {});
  }

  deleteCourse(id: string): void {
    this.courses = this.courses.filter((c: CourseRecord) => c.id !== id);
    LocalStore.saveSchedule({ semester: this.semester, courses: this.courses });
    pushWidgetsUpdate(FORM_NAME_SCHEDULE).catch(() => {});
  }

  updateSemesterConfig(semester: SemesterConfig): void {
    this.semester = semester;
    LocalStore.saveSchedule({ semester: this.semester, courses: this.courses });
    pushWidgetsUpdate(FORM_NAME_SCHEDULE).catch(() => {});
  }

  // === 考试 CRUD ===
  upsertExam(exam: ExamRecord): void {
    const next = this.exams.slice();
    const idx = next.findIndex((e: ExamRecord) => e.id === exam.id);
    if (idx >= 0) {
      next[idx] = exam;
    } else {
      next.push(exam);
    }
    next.sort((a: ExamRecord, b: ExamRecord) => a.startStampMs - b.startStampMs);
    this.exams = next;
    LocalStore.saveExams(next);
    pushWidgetsUpdate(FORM_NAME_EXAM).catch(() => {});
  }

  mergeExams(incoming: ExamRecord[]): number {
    const keys: Set<string> = new Set();
    for (let i = 0; i < this.exams.length; i++) {
      keys.add(`${this.exams[i].subject}|${this.exams[i].timeText}`);
    }
    const next = this.exams.slice();
    let added = 0;
    for (let i = 0; i < incoming.length; i++) {
      const k = `${incoming[i].subject}|${incoming[i].timeText}`;
      if (!keys.has(k)) {
        keys.add(k);
        next.push(incoming[i]);
        added++;
      }
    }
    if (added > 0) {
      next.sort((a: ExamRecord, b: ExamRecord) => a.startStampMs - b.startStampMs);
      this.exams = next;
      LocalStore.saveExams(next);
      pushWidgetsUpdate(FORM_NAME_EXAM).catch(() => {});
    }
    return added;
  }

  replaceImportedExams(incoming: ExamRecord[]): void {
    const next = incoming.slice();
    next.sort((a: ExamRecord, b: ExamRecord) => a.startStampMs - b.startStampMs);
    this.exams = next;
    LocalStore.saveExams(next);
    pushWidgetsUpdate(FORM_NAME_EXAM).catch(() => {});
  }

  clearExams(): void {
    this.exams = [];
    LocalStore.saveExams([]);
    pushWidgetsUpdate(FORM_NAME_EXAM).catch(() => {});
  }

  deleteExam(id: string): void {
    this.exams = this.exams.filter((e: ExamRecord) => e.id !== id);
    LocalStore.saveExams(this.exams);
    pushWidgetsUpdate(FORM_NAME_EXAM).catch(() => {});
  }

  // === 待办 CRUD ===
  upsertTodo(todo: TodoRecord): void {
    const next = this.todos.slice();
    const idx = next.findIndex((t: TodoRecord) => t.id === todo.id);
    if (idx >= 0) {
      next[idx] = todo;
    } else {
      next.unshift(todo);
    }
    this.todos = next;
    LocalStore.saveTodos(next);
  }

  toggleTodo(id: string): void {
    const next = this.todos.map((t: TodoRecord): TodoRecord => {
      if (t.id !== id) {
        return t;
      }
      return {
        id: t.id,
        title: t.title,
        courseName: t.courseName,
        dueText: t.dueText,
        dueStampMs: t.dueStampMs,
        channel: t.channel,
        priority: t.priority,
        completed: !t.completed
      };
    });
    this.todos = next;
    LocalStore.saveTodos(next);
  }

  deleteTodo(id: string): void {
    this.todos = this.todos.filter((t: TodoRecord) => t.id !== id);
    LocalStore.saveTodos(this.todos);
  }

  clearCompletedTodos(): number {
    const before = this.todos.length;
    this.todos = this.todos.filter((t: TodoRecord) => !t.completed);
    LocalStore.saveTodos(this.todos);
    return before - this.todos.length;
  }

  recordFocusSession(minutes: number): void {
    const cur = LocalStore.loadFocusStats();
    const next: FocusStats = {
      todayKey: cur.todayKey,
      todaySessions: cur.todaySessions + 1,
      todayMinutes: cur.todayMinutes + minutes,
      totalSessions: cur.totalSessions + 1,
      totalMinutes: cur.totalMinutes + minutes
    };
    this.focusStats = next;
    LocalStore.saveFocusStats(next);
  }

  // === GPA CRUD ===
  upsertGpa(record: GpaRecord): void {
    const next = this.gpaList.slice();
    const idx = next.findIndex((g: GpaRecord) => g.id === record.id);
    if (idx >= 0) {
      next[idx] = record;
    } else {
      next.push(record);
    }
    this.gpaList = next;
    LocalStore.saveGpa(next);
  }

  deleteGpa(id: string): void {
    this.gpaList = this.gpaList.filter((g: GpaRecord) => g.id !== id);
    LocalStore.saveGpa(this.gpaList);
  }

  // === Canvas 账号管理（令牌存入 AssetStoreKit 硬件安全库） ===
  getFullCanvasAccounts(onlySelected: boolean = false): CanvasAccountFull[] {
    const out: CanvasAccountFull[] = [];
    for (let i = 0; i < this.canvasAccounts.length; i++) {
      const m = this.canvasAccounts[i];
      if (onlySelected && !m.selected) {
        continue;
      }
      const token = SecureVault.getCanvasToken(m.id);
      if (token !== '') {
        out.push({
          id: m.id,
          displayName: m.displayName,
          groupName: m.groupName,
          selected: m.selected,
          pinned: m.pinned,
          tokenPreview: m.tokenPreview,
          accessToken: token
        });
      }
    }
    return out;
  }

  upsertCanvasAccount(acc: CanvasAccountFull): void {
    SecureVault.saveCanvasToken(acc.id, acc.accessToken);
    const meta: CanvasAccountMeta = {
      id: acc.id,
      displayName: acc.displayName,
      groupName: acc.groupName,
      selected: acc.selected,
      pinned: acc.pinned,
      tokenPreview: acc.accessToken.slice(0, 34)
    };
    const next = this.canvasAccounts.slice();
    const idx = next.findIndex((m: CanvasAccountMeta) => m.id === acc.id);
    if (idx >= 0) {
      next[idx] = meta;
    } else {
      next.push(meta);
    }
    next.sort((a: CanvasAccountMeta, b: CanvasAccountMeta) => (b.pinned ? 1 : 0) - (a.pinned ? 1 : 0));
    this.canvasAccounts = next;
    LocalStore.saveCanvasAccountsMeta(next);
  }

  importCanvasAccounts(incoming: CanvasAccountFull[]): number {
    const existingTokens: Set<string> = new Set();
    const currentFull = this.getFullCanvasAccounts(false);
    for (let i = 0; i < currentFull.length; i++) {
      existingTokens.add(currentFull[i].accessToken);
    }
    let added = 0;
    const next = this.canvasAccounts.slice();
    for (let i = 0; i < incoming.length; i++) {
      const acc = incoming[i];
      if (existingTokens.has(acc.accessToken)) {
        continue;
      }
      existingTokens.add(acc.accessToken);
      SecureVault.saveCanvasToken(acc.id, acc.accessToken);
      next.push({
        id: acc.id,
        displayName: acc.displayName,
        groupName: acc.groupName,
        selected: true,
        pinned: acc.pinned,
        tokenPreview: acc.accessToken.slice(0, 34)
      });
      added++;
    }
    if (added > 0) {
      next.sort((a: CanvasAccountMeta, b: CanvasAccountMeta) => (b.pinned ? 1 : 0) - (a.pinned ? 1 : 0));
      this.canvasAccounts = next;
      LocalStore.saveCanvasAccountsMeta(next);
    }
    return added;
  }

  toggleCanvasSelected(id: string): void {
    const next = this.canvasAccounts.map((m: CanvasAccountMeta): CanvasAccountMeta => {
      if (m.id !== id) {
        return m;
      }
      return {
        id: m.id,
        displayName: m.displayName,
        groupName: m.groupName,
        selected: !m.selected,
        pinned: m.pinned,
        tokenPreview: m.tokenPreview
      };
    });
    this.canvasAccounts = next;
    LocalStore.saveCanvasAccountsMeta(next);
  }

  setAllCanvasSelected(selected: boolean): void {
    const next = this.canvasAccounts.map((m: CanvasAccountMeta): CanvasAccountMeta => {
      return {
        id: m.id,
        displayName: m.displayName,
        groupName: m.groupName,
        selected: selected,
        pinned: m.pinned,
        tokenPreview: m.tokenPreview
      };
    });
    this.canvasAccounts = next;
    LocalStore.saveCanvasAccountsMeta(next);
  }

  toggleCanvasPinned(id: string): void {
    const next = this.canvasAccounts.map((m: CanvasAccountMeta): CanvasAccountMeta => {
      if (m.id !== id) {
        return m;
      }
      return {
        id: m.id,
        displayName: m.displayName,
        groupName: m.groupName,
        selected: m.selected,
        pinned: !m.pinned,
        tokenPreview: m.tokenPreview
      };
    });
    next.sort((a: CanvasAccountMeta, b: CanvasAccountMeta) => (b.pinned ? 1 : 0) - (a.pinned ? 1 : 0));
    this.canvasAccounts = next;
    LocalStore.saveCanvasAccountsMeta(next);
  }

  deleteCanvasAccount(id: string): void {
    SecureVault.removeCanvasToken(id);
    this.canvasAccounts = this.canvasAccounts.filter((m: CanvasAccountMeta) => m.id !== id);
    LocalStore.saveCanvasAccountsMeta(this.canvasAccounts);
  }

  addCanvasHistory(record: CanvasHistoryRecord): void {
    const next = [record, ...this.canvasHistory].slice(0, 50);
    this.canvasHistory = next;
    LocalStore.saveCanvasHistory(next);
  }

  clearCanvasHistory(): void {
    this.canvasHistory = [];
    LocalStore.saveCanvasHistory([]);
  }
}

export default new AppStateStore();
