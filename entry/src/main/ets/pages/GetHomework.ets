import { webview } from '@kit.ArkWeb';
import { picker, fileUri } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { ExceptionPrompt, MarginType } from '@kit.ArkUI';
import { HdsSnackBar, SnackBarOperationType } from '@kit.UIDesignKit';
import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import PasswordDialog from '../view/PasswordDialog';
import accountInfoProvider from '../utils/Encryption';
import { fillInformationJS } from '../utils/tools';
import UnifiedPreferences, { PASSWORD_KEY, REMIND_KEY, UID_KEY } from '../utils/UnifyPreference';
import { addItem, getItems, TodoItem } from '../utils/TodoStorage';
import { hostContext } from '../constants/BasicConstants';
import { CanvasRawTodoItem, parseCanvasTodoItems } from '../utils/tongji/TongjiScheduleParser';

let eachDownloadPercent = new Map<string, number>();

interface CanvasHomeworkEnvelope {
  source?: string;
  items?: CanvasRawTodoItem[];
  error?: string;
}

/**
 * 统一 ArkWeb Bridge：保留自动填充接口并增加异步回调 onHomeworkResult，
 * 彻底解决 ArkWeb runJavaScript 无法等待 async Promise 返回值的问题。
 */
class CanvasHomeworkBridge {
  private onResultCallback: (payloadJson: string) => void;

  constructor(onResultCallback: (payloadJson: string) => void) {
    this.onResultCallback = onResultCallback;
  }

  getUID(): string {
    return accountInfoProvider.getUID();
  }

  getPassword(): string {
    return accountInfoProvider.getPassword();
  }

  onHomeworkResult(payloadJson: string): void {
    this.onResultCallback(payloadJson);
  }
}

/**
 * 无侵入式 Canvas 网络响应捕获器：顺带记录页面自身加载的 planner / todo / assignments JSON（自动剥离 while(1);）。
 */
const CANVAS_NETWORK_HOOK_JS: string = `
(() => {
  if (window.__tjCanvasHooked) return 'already';
  window.__tjCanvasHooked = true;
  window.__tjCanvasCaptured = [];

  const record = (url, rawText) => {
    try {
      if (!url || !rawText) return;
      const u = String(url).toLowerCase();
      if (u.indexOf('/api/v1/') === -1) return;
      if (u.indexOf('planner') === -1 && u.indexOf('todo') === -1 && u.indexOf('upcoming') === -1 && u.indexOf('assignment') === -1 && u.indexOf('missing_submission') === -1) {
        return;
      }
      const clean = String(rawText).replace(/^while\\(1\\);\\s*/, '').trim();
      if (!clean || (clean[0] !== '{' && clean[0] !== '[')) return;
      const json = JSON.parse(clean);
      window.__tjCanvasCaptured.unshift({ url: url, json: json, ts: Date.now() });
      if (window.__tjCanvasCaptured.length > 16) window.__tjCanvasCaptured.length = 16;
    } catch (e) {}
  };

  if (typeof window.fetch === 'function') {
    const origFetch = window.fetch.bind(window);
    window.fetch = function(input, init) {
      const reqUrl = typeof input === 'string' ? input : (input && input.url ? input.url : '');
      return origFetch(input, init).then((resp) => {
        try {
          resp.clone().text().then((txt) => record(reqUrl, txt)).catch(() => {});
        } catch (e) {}
        return resp;
      });
    };
  }

  if (window.XMLHttpRequest) {
    const origOpen = XMLHttpRequest.prototype.open;
    const origSend = XMLHttpRequest.prototype.send;
    XMLHttpRequest.prototype.open = function(method, url) {
      this.__tjUrl = url ? String(url) : '';
      return origOpen.apply(this, arguments);
    };
    XMLHttpRequest.prototype.send = function() {
      this.addEventListener('load', function() {
        try {
          if (this.responseType === '' || this.responseType === 'text') {
            record(this.__tjUrl, this.responseText);
          }
        } catch (e) {}
      });
      return origSend.apply(this, arguments);
    };
  }
  return 'ok';
})()
`;

/**
 * 同济 Canvas（canvas.tongji.edu.cn）多源课程作业提取引擎：
 * - 统一剥离 Canvas REST API 的 `while(1);` 防劫持前缀；
 * - 依次覆盖：当前作业详情页 -> 当前课程作业列表 -> Canvas Planner / Todo / Upcoming / Missing
 *   -> 全部在修课程未完成/近期作业 -> 已捕获网络数据 -> 当前页面 DOM 兜底；
 * - 通过 `infoProvider.onHomeworkResult(...)` 异步回传 ArkTS。
 */
const CANVAS_HOMEWORK_EXTRACT_JS: string = `
(async () => {
  const out = { source: '', items: [] };
  const seenKeys = new Set();
  const seenUrls = new Set();

  const stripHtml = (s) => String(s || '').replace(/<[^>]+>/g, ' ').replace(/&nbsp;/g, ' ').replace(/\\s+/g, ' ').trim();

  const canonicalCanvasUrl = (u) => {
    const raw = String(u || '').trim();
    const m = raw.match(/\/courses\/(\d+)\/(assignments|quizzes|discussion_topics)\/(\d+)/i);
    if (m) return ('/courses/' + m[1] + '/' + m[2].toLowerCase() + '/' + m[3]);
    return raw.replace(/[?#].*$/, '').replace(/\/+$/, '').toLowerCase();
  };

  const fetchCanvasJson = async (url) => {
    try {
      const resp = await fetch(url, {
        credentials: 'include',
        headers: { 'Accept': 'application/json+canvas-string-ids, application/json, text/plain, */*' }
      });
      if (!resp.ok) return null;
      const txt = await resp.text();
      const clean = String(txt || '').replace(/^while\\(1\\);\\s*/, '').trim();
      if (!clean || (clean[0] !== '{' && clean[0] !== '[')) return null;
      return JSON.parse(clean);
    } catch (e) {
      return null;
    }
  };

  const pushItem = (title, courseName, description, dueAt, htmlUrl) => {
    const cleanTitle = stripHtml(title);
    if (!cleanTitle) return;
    const normUrl = canonicalCanvasUrl(htmlUrl);
    if (normUrl && seenUrls.has(normUrl)) return;
    const dueMs = dueAt ? Date.parse(String(dueAt)) : 0;
    const dueMin = (!isNaN(dueMs) && dueMs > 0) ? Math.floor(dueMs / 60000) : 0;
    const key = cleanTitle.toLowerCase() + '|' + dueMin;
    if (seenKeys.has(key)) return;
    seenKeys.add(key);
    if (normUrl) seenUrls.add(normUrl);
    out.items.push({
      title: cleanTitle,
      courseName: stripHtml(courseName),
      description: stripHtml(description).slice(0, 240),
      dueAt: dueAt ? String(dueAt) : '',
      htmlUrl: htmlUrl ? String(htmlUrl) : ''
    });
  };

  const ingestAssignmentObj = (a, fallbackCourse) => {
    if (!a || typeof a !== 'object') return;
    const title = a.name || a.title || '';
    if (!title) return;
    const sub = a.submission || {};
    const isSubmitted = sub.workflow_state === 'submitted' || sub.workflow_state === 'graded' || Boolean(sub.submitted_at);
    if (isSubmitted) return;
    const due = a.due_at || a.lock_at || '';
    const url = a.html_url || '';
    pushItem(title, fallbackCourse || a.context_name || '', a.description || '', due, url);
  };

  const path = window.location.pathname || '';

  // 1. 当前位于单个作业详情页 (/courses/<id>/assignments/<id>)
  const singleMatch = path.match(/^\\/courses\\/(\\d+)\\/assignments\\/(\\d+)/);
  if (singleMatch) {
    const a = await fetchCanvasJson('/api/v1/courses/' + singleMatch[1] + '/assignments/' + singleMatch[2]);
    const crumb = document.querySelector('#breadcrumbs li:nth-child(2) a, .ic-app-crumbs li:nth-child(2) a');
    const courseTitle = crumb ? crumb.textContent : '';
    if (a && a.name) {
      pushItem(a.name, courseTitle, a.description || '', a.due_at || a.lock_at || '', a.html_url || window.location.href);
      out.source = 'single_assignment_api';
    } else {
      const h1 = document.querySelector('h1.title, .assignment-title h1, h1');
      if (h1) {
        pushItem(h1.textContent, courseTitle, '', '', window.location.href);
        out.source = 'single_assignment_dom';
      }
    }
    if (out.items.length > 0) {
      window.infoProvider.onHomeworkResult(JSON.stringify(out));
      return;
    }
  }

  // 2. 当前位于某门课程的作业列表页 (/courses/<id>/assignments)
  const courseListMatch = path.match(/^\\/courses\\/(\\d+)\\/assignments\\/?$/);
  if (courseListMatch) {
    const crumb = document.querySelector('#breadcrumbs li:nth-child(2) a, .ic-app-crumbs li:nth-child(2) a');
    const courseTitle = crumb ? crumb.textContent : '';
    const arr = await fetchCanvasJson('/api/v1/courses/' + courseListMatch[1] + '/assignments?include[]=submission&per_page=50');
    if (Array.isArray(arr)) {
      const nowMs = Date.now();
      for (let i = 0; i < arr.length; i++) {
        const a = arr[i];
        if (!a) continue;
        // 仅导入未截止、近期 14 天内或无截止日期但未提交的作业
        const dueMs = a.due_at ? Date.parse(a.due_at) : 0;
        if (dueMs > 0 && dueMs < nowMs - 14 * 86400000) continue;
        ingestAssignmentObj(a, courseTitle);
      }
      if (out.items.length > 0) {
        out.source = 'course_assignments_api';
        window.infoProvider.onHomeworkResult(JSON.stringify(out));
        return;
      }
    }
  }

  // 3. 并发查询 Canvas 个人待办核心接口：Planner / Todo / Upcoming / Missing
  const startIso = new Date(Date.now() - 7 * 86400000).toISOString();
  const [plannerRes, todoRes, upcomingRes, missingRes] = await Promise.all([
    fetchCanvasJson('/api/v1/planner/items?start_date=' + encodeURIComponent(startIso) + '&per_page=60'),
    fetchCanvasJson('/api/v1/users/self/todo?per_page=50'),
    fetchCanvasJson('/api/v1/users/self/upcoming_events?per_page=50'),
    fetchCanvasJson('/api/v1/users/self/missing_submissions?include[]=course&per_page=30')
  ]);

  if (Array.isArray(plannerRes)) {
    for (let i = 0; i < plannerRes.length; i++) {
      const p = plannerRes[i] || {};
      const type = String(p.plannable_type || '').toLowerCase();
      if (type !== 'assignment' && type !== 'quiz' && type !== 'discussion_topic') continue;
      const sub = p.submissions || {};
      if (sub && (sub.submitted === true || sub.graded === true || sub.excused === true)) continue;
      const pl = p.plannable || {};
      const title = pl.title || pl.name || '';
      const due = pl.due_at || p.plannable_date || '';
      const rawUrl = p.html_url || pl.html_url || '';
      const fullUrl = rawUrl && rawUrl.startsWith('/') ? (window.location.origin + rawUrl) : rawUrl;
      pushItem(title, p.context_name || '', '', due, fullUrl);
    }
    if (out.items.length > 0 && !out.source) out.source = 'planner_api';
  }

  if (Array.isArray(todoRes)) {
    for (let i = 0; i < todoRes.length; i++) {
      const t = todoRes[i] || {};
      const a = t.assignment || {};
      pushItem(a.name || t.title || '', t.context_name || '', a.description || '', a.due_at || '', a.html_url || t.html_url || '');
    }
    if (out.items.length > 0 && !out.source) out.source = 'todo_api';
  }

  if (Array.isArray(upcomingRes)) {
    for (let i = 0; i < upcomingRes.length; i++) {
      const ev = upcomingRes[i] || {};
      const a = ev.assignment || {};
      if (!a.name && ev.type !== 'assignment') continue;
      pushItem(a.name || ev.title || '', ev.context_name || '', a.description || ev.description || '', a.due_at || ev.end_at || ev.start_at || '', a.html_url || ev.html_url || '');
    }
    if (out.items.length > 0 && !out.source) out.source = 'upcoming_api';
  }

  if (Array.isArray(missingRes)) {
    const nowMs = Date.now();
    for (let i = 0; i < missingRes.length; i++) {
      const m = missingRes[i] || {};
      const dueMs = m.due_at ? Date.parse(m.due_at) : 0;
      if (dueMs > 0 && dueMs < nowMs - 30 * 86400000) continue;
      const cName = (m.course && m.course.name) ? m.course.name : '';
      pushItem(m.name || '', cName, m.description || '', m.due_at || '', m.html_url || '');
    }
    if (out.items.length > 0 && !out.source) out.source = 'missing_api';
  }

  // 4. 若上述待办接口无记录，主动扫描当前全部在修课程的近期/未提交作业
  if (out.items.length === 0) {
    const courses = await fetchCanvasJson('/api/v1/courses?enrollment_state=active&per_page=30');
    if (Array.isArray(courses) && courses.length > 0) {
      const activeCourses = courses.filter(c => c && c.id && c.name).slice(0, 15);
      const lists = await Promise.all(activeCourses.map(async (c) => {
        const up = await fetchCanvasJson('/api/v1/courses/' + c.id + '/assignments?bucket=upcoming&include[]=submission&per_page=20');
        const un = await fetchCanvasJson('/api/v1/courses/' + c.id + '/assignments?bucket=unsubmitted&include[]=submission&per_page=20');
        return {
          courseName: c.name,
          list: (Array.isArray(up) ? up : []).concat(Array.isArray(un) ? un : [])
        };
      }));
      const nowMs = Date.now();
      for (let i = 0; i < lists.length; i++) {
        const bucket = lists[i];
        for (let j = 0; j < bucket.list.length; j++) {
          const a = bucket.list[j];
          const dueMs = a && a.due_at ? Date.parse(a.due_at) : 0;
          if (dueMs > 0 && dueMs < nowMs - 14 * 86400000) continue;
          ingestAssignmentObj(a, bucket.courseName);
        }
      }
      if (out.items.length > 0) out.source = 'active_courses_api';
    }
  }

  // 5. 被动捕获的网络响应兜底
  if (out.items.length === 0 && Array.isArray(window.__tjCanvasCaptured)) {
    for (let i = 0; i < window.__tjCanvasCaptured.length; i++) {
      const arr = window.__tjCanvasCaptured[i].json;
      if (!Array.isArray(arr)) continue;
      for (let j = 0; j < arr.length; j++) {
        const x = arr[j] || {};
        if (x.assignment) {
          ingestAssignmentObj(x.assignment, x.context_name || '');
        } else if (x.plannable && (x.plannable.title || x.plannable.name)) {
          pushItem(x.plannable.title || x.plannable.name, x.context_name || '', '', x.plannable.due_at || x.plannable_date || '', x.html_url || '');
        } else if (x.name && x.due_at) {
          ingestAssignmentObj(x, '');
        }
      }
      if (out.items.length > 0) {
        out.source = 'captured_api';
        break;
      }
    }
  }

  // 6. 页面 DOM 兜底提取（适用于已在课程作业列表或仪表盘看到作业卡片时）
  if (out.items.length === 0) {
    try {
      const crumb = document.querySelector('#breadcrumbs li:nth-child(2) a, .ic-app-crumbs li:nth-child(2) a');
      const fallbackCourse = crumb ? crumb.textContent : '';
      const rows = document.querySelectorAll('.ig-row, .assignment, .PlannerItem-styles__root, .todo-list-item, li.todo');
      for (let i = 0; i < rows.length; i++) {
        const el = rows[i];
        const link = el.querySelector('a.ig-title, a[href*="/assignments/"], a[href*="/quizzes/"], a');
        if (!link) continue;
        const title = (link.textContent || '').trim();
        if (!title) continue;
        const href = link.getAttribute('href') || '';
        const fullUrl = href.startsWith('/') ? (window.location.origin + href) : href;
        pushItem(title, fallbackCourse, '', '', fullUrl);
      }
      if (out.items.length > 0) out.source = 'dom_fallback';
    } catch (e) {}
  }

  try {
    if (window.infoProvider && typeof window.infoProvider.onHomeworkResult === 'function') {
      window.infoProvider.onHomeworkResult(JSON.stringify(out));
    }
  } catch (e) {}
})();
`;

@Builder
export function GHWBuilder(_name: string) {
  HomeworkImportPage();
}

@Entry
@Component
struct HomeworkImportPage {
  webviewController: webview.WebviewController = new webview.WebviewController();
  downloadDelegate: webview.WebDownloadDelegate = new webview.WebDownloadDelegate();
  pathStack: NavPathStack = new NavPathStack();
  webAutoDarkMode: boolean = UnifiedPreferences.getBoolSync('webAutoDarkMode', true);
  haveTriedLogin: boolean = false;
  private extractTimer: number = -1;
  private bridge: CanvasHomeworkBridge = new CanvasHomeworkBridge((payloadJson: string) => {
    this.handleHomeworkResult(payloadJson);
  });

  dialogController: CustomDialogController = new CustomDialogController({
    builder: PasswordDialog({
      isFromSetting: false,
      onConfirm: () => {
        this.haveTriedLogin = true;
        this.webviewController.runJavaScript(fillInformationJS);
      }
    }),
    autoCancel: false
  });
  @State loadingProgress: number = 0;
  @State loadError: string = '';
  @State showGetHint: boolean = true;
  @State isImporting: boolean = false;
  @State downloadPercent: number = 100;
  @State downloadItemNum: number = 0;
  @State downloadItemTotal: number = 0;

  aboutToDisappear(): void {
    this.clearExtractTimer();
  }

  private clearExtractTimer(): void {
    if (this.extractTimer !== -1) {
      clearTimeout(this.extractTimer);
      this.extractTimer = -1;
    }
  }

  private toast(msg: ResourceStr): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
    } catch (_e) {
      // ignore
    }
  }

  /** 导入同济 Canvas 当前作业或一键批量同步 Canvas 待办作业到 TodoStorage（自动按标题+DDL去重） */
  importHomework(): void {
    if (this.isImporting) {
      return;
    }
    const currentUrl = this.webviewController.getUrl();
    if (!currentUrl.includes('canvas.tongji.edu.cn')) {
      this.toast('请先完成同济统一身份认证登录，进入 Canvas 平台后再点击导入');
      return;
    }

    this.isImporting = true;
    this.clearExtractTimer();
    this.extractTimer = setTimeout(() => {
      if (this.isImporting) {
        this.isImporting = false;
        this.toast('Canvas 作业拉取超时，请稍后重试或进入具体课程作业页后再点导入');
      }
    }, 15000);

    try {
      this.webviewController.runJavaScript(CANVAS_HOMEWORK_EXTRACT_JS, (error) => {
        if (error) {
          this.clearExtractTimer();
          this.isImporting = false;
          this.toast($r('app.string.import_failed'));
        }
      });
    } catch (_e) {
      this.clearExtractTimer();
      this.isImporting = false;
      this.toast($r('app.string.import_failed'));
    }
  }

  private handleHomeworkResult(payloadJson: string): void {
    this.clearExtractTimer();
    this.isImporting = false;
    try {
      const envelope = JSON.parse(payloadJson) as CanvasHomeworkEnvelope;
      const rawList = envelope.items ?? [];
      const parsed = parseCanvasTodoItems(rawList);
      if (parsed.length === 0) {
        this.toast('未检测到未提交的 Canvas 作业，也可进入具体课程的「作业」页后再点导入');
        return;
      }
      const existingSnapshot: TodoItem[] = getItems().slice();
      let addedCount = 0;
      for (let i = 0; i < parsed.length; i++) {
        const candidate: TodoItem = parsed[i];
        const candUrl = extractCanvasResourceKey(candidate.description);
        const duplicated = existingSnapshot.some((ex: TodoItem): boolean => {
          const exUrl = extractCanvasResourceKey(ex.description);
          if (candUrl !== '' && exUrl !== '' && candUrl === exUrl) {
            return true;
          }
          const sameTitle = ex.text.trim() === candidate.text.trim();
          const sameCourse = (ex.course ?? '').trim() === (candidate.course ?? '').trim();
          const sameDdl = Math.abs((ex.ddl ?? 0) - (candidate.ddl ?? 0)) <= 120000;
          return sameTitle && sameCourse && sameDdl;
        });
        if (!duplicated) {
          addItem(candidate);
          existingSnapshot.push(candidate);
          addedCount++;
        }
      }
      if (addedCount === 0) {
        this.toast(`检测到 ${parsed.length} 项 Canvas 作业，均已存在于待办列表中`);
      } else {
        this.toast(`成功从 Canvas 导入 ${addedCount} 项作业到待办`);
        this.webviewController.terminateRenderProcess();
        this.pathStack.pop();
      }
    } catch (_e) {
      this.toast($r('app.string.import_failed'));
    }
  }

  @Builder
  customTitle() {
    Row({ space: 6 }) {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.close'))
          .height(20)
          .draggable(false)
      }
      .height(38)
      .width(38)
      .onClick(() => {
        this.webviewController.terminateRenderProcess();
        this.pathStack.pop();
      })

      Text('导入 Canvas 作业')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.normal_text'))
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.back'))
          .height(20)
          .draggable(false)
      }
      .height(38)
      .width(38)
      .onClick(() => {
        if (this.webviewController.accessBackward()) {
          this.webviewController.backward();
        } else {
          this.toast($r('app.string.already_first_page'));
        }
      })

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.refresh'))
          .height(20)
          .draggable(false)
      }
      .height(38)
      .width(38)
      .onClick(() => this.webviewController.refresh())

      Button() {
        Row({ space: 4 }) {
          if (this.isImporting) {
            LoadingProgress()
              .width(14)
              .height(14)
              .color(Color.White)
          }
          Text(this.isImporting ? '导入中' : '导入作业')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
        }
        .padding({ left: 12, right: 12 })
      }
      .height(36)
      .borderRadius(18)
      .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
      .enabled(!this.isImporting)
      .onClick(() => this.importHomework())
    }
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center)
    .height(56)
    .width('100%')
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Web({ src: 'https://canvas.tongji.edu.cn/', controller: this.webviewController })
          .javaScriptProxy({
            object: this.bridge,
            name: 'infoProvider',
            methodList: ['getUID', 'getPassword', 'onHomeworkResult'],
            controller: this.webviewController,
            asyncMethodList: []
          })
          .domStorageAccess(true)
          .databaseAccess(true)
          .fileAccess(true)
          .javaScriptAccess(true)
          .mixedMode(MixedMode.All)
          .multiWindowAccess(true)
          .onWindowNew((event) => {
            if (event && event.targetUrl) {
              this.webviewController.loadUrl(event.targetUrl);
            }
            if (event && event.handler) {
              event.handler.setWebController(null);
            }
          })
          .width('100%')
          .height('100%')
          .darkMode(this.webAutoDarkMode ? WebDarkMode.Auto : WebDarkMode.Off)
          .forceDarkAccess(this.webAutoDarkMode)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
          .onErrorReceive((event) => {
            if (event && event.request.isMainFrame()) {
              this.loadError = event.error.getErrorInfo();
            }
          })
          .onProgressChange((event) => {
            if (event) {
              this.loadingProgress = event.newProgress;
            }
          })
          .onControllerAttached(() => {
            try {
              this.downloadDelegate.onBeforeDownload((webDownloadItem: webview.WebDownloadItem) => {
                this.downloadItemNum++;
                this.downloadItemTotal++;
                getDownloadPathFromPicker().then((downloadPath) => {
                  if (downloadPath !== '') {
                    webDownloadItem.start(downloadPath + '/' + webDownloadItem.getSuggestedFileName());
                  }
                });
              });
              this.downloadDelegate.onDownloadUpdated((webDownloadItem: webview.WebDownloadItem) => {
                eachDownloadPercent.set(webDownloadItem.getGuid(), webDownloadItem.getPercentComplete());
                this.downloadPercent = 0;
                if (this.downloadItemTotal !== 0) {
                  for (const value of eachDownloadPercent.values()) {
                    this.downloadPercent += value / this.downloadItemTotal;
                  }
                }
              });
              this.downloadDelegate.onDownloadFailed((webDownloadItem: webview.WebDownloadItem) => {
                this.toast($r('app.string.download_failed_s', webDownloadItem.getLastErrorCode()));
              });
              this.downloadDelegate.onDownloadFinish((webDownloadItem: webview.WebDownloadItem) => {
                this.downloadItemNum--;
                if (this.downloadItemNum === 0) {
                  eachDownloadPercent.clear();
                  this.downloadItemTotal = 0;
                  new HdsSnackBar(this.getUIContext()).show(
                    { icon: $r('sys.symbol.checkmark_circle') },
                    {
                      title: $r('app.string.download_finish'),
                      content: $r('app.string.whether_open_file_manager')
                    },
                    {
                      operationType: SnackBarOperationType.TEXT_WITH_CLOSE,
                      content: $r('app.string.yes'),
                      onContentClick: () => {
                        try {
                          hostContext().openLink('filemanager://openDirectory', {
                            parameters: { 'fileUri': 'file://docs' + webDownloadItem.getFullPath() }
                          });
                        } catch (paramError) {
                          console.error(`Failed to start link: ${JSON.stringify(paramError)}`);
                        }
                      }
                    }
                  );
                }
              });
              this.webviewController.setDownloadDelegate(this.downloadDelegate);
            } catch (error) {
              console.error(`DownloadDelegate setup failed: ${JSON.stringify(error)}`);
            }
          })
          .onPageBegin(() => {
            this.loadError = '';
          })
          .onPageEnd(() => {
            const currentUrl = this.webviewController.getUrl();
            if (currentUrl.includes('canvas.tongji.edu.cn')) {
              this.webviewController.runJavaScript(CANVAS_NETWORK_HOOK_JS, () => {});
            }
            if (!this.haveTriedLogin && (currentUrl.includes('iam.tongji.edu.cn') || currentUrl.includes('ids.tongji.edu.cn'))) {
              if (!(UnifiedPreferences.hasSync(UID_KEY) && UnifiedPreferences.hasSync(PASSWORD_KEY))) {
                if (UnifiedPreferences.getBoolSync(REMIND_KEY, true)) {
                  this.dialogController.open();
                }
              } else {
                this.haveTriedLogin = true;
                this.webviewController.runJavaScript(fillInformationJS, () => {});
              }
            }
          })

        if (this.loadError !== '') {
          Column() {
            Column() {
              Image($r('app.media.thinking'))
                .layoutWeight(1)
                .objectFit(ImageFit.Contain)
                .constraintSize({ maxWidth: '60%', maxHeight: 300 })
              Text($r('app.string.network_error'))
                .fontWeight(FontWeight.Bold)
                .fontSize(26)
                .fontColor($r('app.color.red'))
              Text($r('app.string.network_error_explain', this.loadError))
                .textAlign(TextAlign.Center)
                .margin({ top: 6, bottom: 10 })
              Row({ space: 6 }) {
                Button($r('app.string.refresh'))
                  .onClick(() => this.webviewController.refresh())
                Button($r('app.string.close_this_hint'))
                  .onClick(() => {
                    this.loadError = '';
                  })
              }
            }
            .padding({ left: 12, right: 12 })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .backgroundColor(BackgroundImage.pageBgColor)
        }

        ExceptionPrompt({
          options: {
            tip: '登录同济 Canvas 后，点右上角「导入作业」自动同步全部课程未交作业（也可进入单门课程作业页导入）',
            marginType: MarginType.DEFAULT_MARGIN,
            marginTop: 7,
            isShown: this.showGetHint,
            icon: $r('app.media.lightbulb')
          },
          onTipClick: () => {
            this.showGetHint = false;
          }
        })

        Line()
          .visibility(this.loadingProgress === 100 ? Visibility.None : Visibility.Visible)
          .width(`${this.loadingProgress}%`)
          .height(3)
          .startPoint([0, 0])
          .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor);

        Row() {
          Blank()
          Row({ space: 5 }) {
            Text($r('app.string.downloading_d', this.downloadItemNum))
              .fontColor(presetColor[BackgroundImage.themeColor].accentColor);
            Progress({ value: this.downloadPercent, total: 100, type: ProgressType.Ring })
              .color(presetColor[BackgroundImage.themeColor].accentColor)
              .style({ strokeWidth: 4, enableScanEffect: true, shadow: true })
              .height(30);
          }
          .backgroundColor($r('app.color.grid_background'))
          .borderRadius(20)
          .padding({ left: 13, top: 5, right: 5, bottom: 5 })
          .visibility(this.downloadItemTotal === 0 ? Visibility.Hidden : Visibility.Visible);
        }
        .width('100%')
        .padding({ left: 5, top: 5, right: 5 })
        .hitTestBehavior(HitTestMode.Transparent);
      }
      .height('100%')
      .width('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
    }
    .title(this.customTitle(), {
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .hideBackButton(true)
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
    .onBackPressed(() => {
      if (this.webviewController.accessBackward()) {
        this.webviewController.backward();
        return true;
      }
      this.webviewController.terminateRenderProcess();
      return false;
    })
  }
}

function extractCanvasResourceKey(description?: string): string {
  if (!description) {
    return '';
  }
  const m = /\/courses\/(\d+)\/(assignments|quizzes|discussion_topics)\/(\d+)/i.exec(description);
  if (m !== null) {
    return `/courses/${m[1]}/${m[2].toLowerCase()}/${m[3]}`;
  }
  return '';
}

function getDownloadPathFromPicker(): Promise<string> {
  return new Promise<string>(resolve => {
    try {
      const documentSaveOptions = new picker.DocumentSaveOptions();
      documentSaveOptions.pickerMode = picker.DocumentPickerMode.DOWNLOAD;
      const documentPicker = new picker.DocumentViewPicker();
      documentPicker.save(documentSaveOptions).then((documentSaveResult: Array<string>) => {
        if (documentSaveResult.length <= 0) {
          resolve('');
          return;
        }
        const uriString = documentSaveResult[0];
        if (!uriString) {
          resolve('');
          return;
        }
        const uri = new fileUri.FileUri(uriString);
        resolve(uri.path);
      }).catch((err: BusinessError) => {
        console.error(`ErrorCode: ${err.code}, Message: ${err.message}`);
        resolve('');
      });
    } catch (_error) {
      resolve('');
    }
  });
}
