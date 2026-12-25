import { webview } from '@kit.ArkWeb';
import { pasteboard } from '@kit.BasicServicesKit';
import { generateId, WebPageParam } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import { normalizeCanvasCookie, verifyCanvasCookie } from '../../core/canvas/CanvasClient';
import {
  parseTongjiExamItems,
  parseTongjiTimetableItems,
  TONGJI_EXAM_EXTRACT_JS,
  TONGJI_NETWORK_HOOK_JS,
  TONGJI_SCHEDULE_EXTRACT_JS,
  TongjiExtractEnvelope,
  toSundayWeekStart
} from '../../core/tongji/TongjiScheduleParser';
import { resolveTongjiCalendarWeek } from '../../core/tongji/TongjiCalendar';
import { GlassIconButton, ImmersiveTopBar } from '../components/CommonWidgets';

const DESKTOP_UA: string =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36';
const MOBILE_UA: string =
  'Mozilla/5.0 (Linux; HarmonyOS 6.0; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36';

class TongjiExtractBridge {
  private onResultCallback: (payloadJson: string) => void;

  constructor(onResultCallback: (payloadJson: string) => void) {
    this.onResultCallback = onResultCallback;
  }

  onExtractResult(payloadJson: string): void {
    this.onResultCallback(payloadJson);
  }
}

@Builder
export function CampusWebPageBuilder() {
  CampusWebPage()
}

@ComponentV2
export struct CampusWebPage {
  private pathStack: NavPathStack = new NavPathStack();
  private controller: webview.WebviewController = new webview.WebviewController();
  private extractTimer: number = -1;
  private extractBridge: TongjiExtractBridge = new TongjiExtractBridge((payloadJson: string) => {
    this.handleExtractResult(payloadJson);
  });

  @Local pageTitle: string = '同济校园服务';
  @Local targetUrl: string = '';
  @Local currentUrl: string = '';
  @Local rawfileName: string = '';
  @Local extractMode: 'none' | 'schedule' | 'exam' | 'canvas_cookie' = 'none';
  @Local progress: number = 0;
  @Local isDesktopUa: boolean = false;
  @Local ready: boolean = false;
  @Local extracting: boolean = false;

  aboutToDisappear(): void {
    this.clearExtractTimer();
  }

  private clearExtractTimer(): void {
    if (this.extractTimer !== -1) {
      clearTimeout(this.extractTimer);
      this.extractTimer = -1;
    }
  }

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2600 });
    } catch (_e) { /* ignore */ }
  }

  private injectNetworkHookIfNeeded(url: string): void {
    if ((url || '').includes('1.tongji.edu.cn')) {
      try {
        this.controller.runJavaScript(TONGJI_NETWORK_HOOK_JS);
      } catch (_e) { /* ignore */ }
    }
  }

  private tryAutofillTongjiIam(url: string): void {
    const uid = AppState.studentId;
    if (uid === '') {
      return;
    }
    const lower = (url || '').toLowerCase();
    if (!lower.includes('ids.tongji.edu.cn') && !lower.includes('iam.tongji.edu.cn')) {
      return;
    }
    const pwd = AppState.loadUnifiedPassword();
    if (pwd === '') {
      return;
    }
    const safeUid = JSON.stringify(uid);
    const safePwd = JSON.stringify(pwd);
    const js = `
      (function(){
        try {
          function setVal(el, v) {
            if (!el) return;
            var desc = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value');
            if (desc && desc.set) { desc.set.call(el, v); } else { el.value = v; }
            el.dispatchEvent(new Event('input', { bubbles: true }));
            el.dispatchEvent(new Event('change', { bubbles: true }));
          }
          var u = document.querySelector('#username, input[name="username"], input[placeholder*="学号"], input[type="text"]');
          var p = document.querySelector('#password, input[name="password"], input[type="password"]');
          if (u && !u.value) setVal(u, ${safeUid});
          if (p && !p.value) setVal(p, ${safePwd});
        } catch(e) {}
      })();
    `;
    try {
      this.controller.runJavaScript(js);
    } catch (_e) { /* ignore */ }
  }

  private startTongjiExtract(mode: 'schedule' | 'exam'): void {
    if (this.extracting) {
      return;
    }
    let liveUrl = this.currentUrl;
    try {
      liveUrl = this.controller.getUrl() || liveUrl;
    } catch (_e) { /* ignore */ }

    if (!liveUrl.includes('1.tongji.edu.cn')) {
      this.toast('请先完成同济统一身份认证登录，进入 1.tongji.edu.cn 后再点击提取');
      return;
    }

    this.extracting = true;
    this.clearExtractTimer();
    this.extractTimer = setTimeout(() => {
      if (this.extracting) {
        this.extracting = false;
        this.toast(mode === 'schedule'
          ? '课表提取超时，请确认已打开「我的课表」页面后重试'
          : '考试提取超时，请确认已打开「我的考试」页面后重试');
      }
    }, 12000);

    const script = mode === 'exam' ? TONGJI_EXAM_EXTRACT_JS : TONGJI_SCHEDULE_EXTRACT_JS;
    try {
      this.controller.runJavaScript(script, (error) => {
        if (error) {
          this.clearExtractTimer();
          this.extracting = false;
          this.toast(mode === 'exam' ? '提取考试失败，请刷新页面后重试' : '提取课表失败，请刷新页面后重试');
        }
      });
    } catch (_e) {
      this.clearExtractTimer();
      this.extracting = false;
      this.toast('网页尚未就绪，请稍后重试');
    }
  }

  private handleExtractResult(payloadJson: string): void {
    this.clearExtractTimer();
    this.extracting = false;
    try {
      const payload = JSON.parse(payloadJson) as TongjiExtractEnvelope;
      if (payload.mode === 'exam' || this.extractMode === 'exam') {
        const exams = parseTongjiExamItems(payload.exams ?? []);
        if (exams.length === 0) {
          this.toast('暂未检测到考试数据，请在同济 1 系统内打开「我的考试 / 排考查询」后再点提取');
          return;
        }
        AppState.replaceImportedExams(exams);
        this.toast(`成功从 1 系统导入 ${exams.length} 场考试安排！`);
        this.pathStack.pop();
        return;
      }

      const courses = parseTongjiTimetableItems(payload.courses ?? []);
      if (courses.length === 0) {
        this.toast('暂未检测到课程表，请在同济 1 系统内打开「我的课表」后再点提取');
        return;
      }

      const calFallback = resolveTongjiCalendarWeek(Date.now());
      const semName = (payload.semesterName && payload.semesterName.trim() !== '')
        ? payload.semesterName.trim()
        : calFallback.semesterName;
      const semBegin = (payload.startTimeMs && payload.startTimeMs > 0)
        ? toSundayWeekStart(payload.startTimeMs)
        : calFallback.sundayBeginMs;
      AppState.updateSemesterConfig({
        name: semName,
        sundayBeginMs: semBegin,
        totalWeeks: Math.max(20, AppState.semester.totalWeeks)
      });
      AppState.replaceCourses(courses);
      this.toast(`成功从 1 系统导入 ${courses.length} 条课程记录！`);
      this.pathStack.pop();
    } catch (_e) {
      this.toast(this.extractMode === 'exam'
        ? '解析考试数据失败，请刷新「我的考试」页面后重试'
        : '解析课表数据失败，请刷新「我的课表」页面后重试');
    }
  }

  private async captureCanvasCookie(): Promise<void> {
    if (this.extracting) {
      return;
    }
    this.extracting = true;
    try {
      const rawCanvas = webview.WebCookieManager.fetchCookieSync('https://canvas.tongji.edu.cn') || '';
      const rawCourses = webview.WebCookieManager.fetchCookieSync('https://courses.tongji.edu.cn') || '';
      const normalized = normalizeCanvasCookie(rawCanvas) || normalizeCanvasCookie(rawCourses);
      if (normalized === '') {
        this.toast('尚未检测到 Canvas 登录态，请先完成统一身份认证待跳转完成');
        this.extracting = false;
        return;
      }
      const check = await verifyCanvasCookie(normalized);
      if (!check.ok) {
        this.toast(`捕获到的会话暂未通过校验：${check.message}`);
        this.extracting = false;
        return;
      }
      const displayName = (check.message !== '凭证有效')
        ? check.message
        : `Canvas 账号 ${AppState.canvasAccounts.length + 1}`;
      AppState.upsertCanvasAccount({
        id: generateId('ca'),
        displayName: displayName,
        groupName: '默认分组',
        selected: true,
        pinned: false,
        tokenPreview: normalized.slice(0, 34),
        accessToken: normalized
      });
      this.toast(`成功捕获并加密保存：${displayName}`);
      this.pathStack.pop();
    } catch (_e) {
      this.toast('抓取 Cookie 失败，请确认已完成统一身份认证');
    }
    this.extracting = false;
  }

  private toggleUa(): void {
    this.isDesktopUa = !this.isDesktopUa;
    try {
      this.controller.setCustomUserAgent(this.isDesktopUa ? DESKTOP_UA : MOBILE_UA);
      this.controller.refresh();
      this.toast(this.isDesktopUa ? '已切换为电脑版视图' : '已切换为手机版视图');
    } catch (_e) { /* ignore */ }
  }

  private async copyCurrentUrl(): Promise<void> {
    const u = this.currentUrl || this.targetUrl;
    if (u === '') {
      return;
    }
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, u);
      await pasteboard.getSystemPasteboard().setData(data);
      this.toast('已复制当前页面链接');
    } catch (_e) { /* ignore */ }
  }

  build() {
    NavDestination() {
      Column() {
        ImmersiveTopBar({
          title: this.pageTitle,
          rightSymbol: this.rawfileName === '' ? $r('sys.symbol.arrow_clockwise') : undefined,
          solidBg: true,
          onBack: () => {
            if (!AppState.settings.webBackPressHome && this.rawfileName === '') {
              try {
                if (this.controller.accessBackward()) {
                  this.controller.backward();
                  return;
                }
              } catch (_e) { /* ignore */ }
            }
            this.pathStack.pop();
          },
          onRightTap: () => {
            try {
              this.controller.refresh();
            } catch (_e) { /* ignore */ }
          }
        })

        if (this.progress > 0 && this.progress < 100) {
          Progress({ value: this.progress, total: 100, type: ProgressType.Linear })
            .width('100%')
            .height(2.5)
            .color($r('app.color.accent'))
        }

        if (this.ready) {
          if (this.rawfileName !== '') {
            Web({ src: $rawfile(this.rawfileName), controller: this.controller })
              .javaScriptAccess(true)
              .domStorageAccess(true)
              .darkMode(WebDarkMode.Auto)
              .forceDarkAccess(true)
              .layoutWeight(1)
              .width('100%')
          } else {
            Web({ src: this.targetUrl, controller: this.controller })
              .javaScriptProxy({
                object: this.extractBridge,
                name: 'tjExtractBridge',
                methodList: ['onExtractResult'],
                controller: this.controller,
                asyncMethodList: []
              })
              .javaScriptAccess(true)
              .domStorageAccess(true)
              .databaseAccess(true)
              .fileAccess(true)
              .mixedMode(MixedMode.All)
              .multiWindowAccess(true)
              .onWindowNew((ev) => {
                if (ev && ev.targetUrl) {
                  try {
                    this.controller.loadUrl(ev.targetUrl);
                  } catch (_e) { /* ignore */ }
                }
                if (ev && ev.handler) {
                  ev.handler.setWebController(null);
                }
              })
              .darkMode(WebDarkMode.Auto)
              .forceDarkAccess(true)
              .onProgressChange((ev) => {
                if (ev) {
                  this.progress = ev.newProgress;
                }
              })
              .onPageBegin((ev) => {
                if (ev && ev.url) {
                  this.currentUrl = ev.url;
                  this.injectNetworkHookIfNeeded(ev.url);
                }
              })
              .onPageEnd((ev) => {
                this.progress = 100;
                if (ev && ev.url) {
                  this.currentUrl = ev.url;
                  this.injectNetworkHookIfNeeded(ev.url);
                  this.tryAutofillTongjiIam(ev.url);
                }
              })
              .layoutWeight(1)
              .width('100%')
          }
        }

        // 专项提取浮条（课表 / 考试 / Canvas Cookie）
        if (this.extractMode !== 'none') {
          Row({ space: 10 }) {
            Text(
              this.extractMode === 'schedule'
                ? '登录 1 系统并打开「我的课表」后点击提取'
                : (this.extractMode === 'exam'
                  ? '登录 1 系统并打开「我的考试」后点击提取'
                  : '登录进入 Canvas 课程页后点击捕获')
            )
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            GlassIconButton({
              symbol: $r('sys.symbol.arrow_down_circle'),
              label: this.extracting
                ? '提取中...'
                : (this.extractMode === 'schedule'
                  ? '提取课表'
                  : (this.extractMode === 'exam' ? '提取考试' : '捕获 Cookie')),
              tint: Color.White,
              bgColor: AppState.isDark ? '#2563EB' : $r('app.color.accent'),
              btnHeight: 36,
              onTap: () => {
                if (this.extractMode === 'schedule') {
                  this.startTongjiExtract('schedule');
                } else if (this.extractMode === 'exam') {
                  this.startTongjiExtract('exam');
                } else if (this.extractMode === 'canvas_cookie') {
                  this.captureCanvasCookie();
                }
              }
            })
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 8, bottom: 8 })
          .backgroundColor(AppState.isDark ? '#CC131B2B' : '#EBFFFFFF')
          .border({ width: { top: 0.6 }, color: $r('app.color.card_border') })
        }

        // 底部液态玻璃浏览器工具栏（仅在线网页显示）
        if (this.rawfileName === '') {
          Row({ space: 8 }) {
            GlassIconButton({
              symbol: $r('sys.symbol.chevron_left'),
              tint: $r('app.color.text_primary'),
              bgColor: $r('app.color.inner_bg'),
              btnHeight: 34,
              onTap: () => {
                try {
                  if (this.controller.accessBackward()) {
                    this.controller.backward();
                  }
                } catch (_e) { /* ignore */ }
              }
            })
            GlassIconButton({
              symbol: $r('sys.symbol.chevron_right'),
              tint: $r('app.color.text_primary'),
              bgColor: $r('app.color.inner_bg'),
              btnHeight: 34,
              onTap: () => {
                try {
                  if (this.controller.accessForward()) {
                    this.controller.forward();
                  }
                } catch (_e) { /* ignore */ }
              }
            })
            GlassIconButton({
              symbol: $r('sys.symbol.arrow_clockwise'),
              tint: $r('app.color.text_primary'),
              bgColor: $r('app.color.inner_bg'),
              btnHeight: 34,
              onTap: () => {
                try {
                  this.controller.refresh();
                } catch (_e) { /* ignore */ }
              }
            })
            Blank()
            GlassIconButton({
              symbol: $r('sys.symbol.phone'),
              label: this.isDesktopUa ? '电脑版' : '手机版',
              btnHeight: 34,
              onTap: () => { this.toggleUa(); }
            })
            GlassIconButton({
              symbol: $r('sys.symbol.link'),
              label: '复制',
              tint: $r('app.color.text_primary'),
              bgColor: $r('app.color.inner_bg'),
              btnHeight: 34,
              onTap: () => { this.copyCurrentUrl(); }
            })
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 8, bottom: AppState.bottomInsetVp + 10 })
          .backgroundColor(AppState.isDark ? '#E6131B2B' : '#F2FFFFFF')
          .border({ width: { top: 0.6 }, color: $r('app.color.card_border') })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.page_bg'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const param = ctx.pathInfo.param as WebPageParam | undefined;
      if (param) {
        this.pageTitle = param.title || '同济校园服务';
        this.targetUrl = param.url || '';
        this.currentUrl = this.targetUrl;
        this.rawfileName = param.rawfile ?? '';
        this.extractMode = param.extractMode ?? 'none';
        if (this.extractMode === 'canvas_cookie') {
          try {
            webview.WebCookieManager.clearAllCookiesSync(true);
          } catch (_e) { /* ignore */ }
        }
      }
      this.ready = true;
    })
    .onBackPressed((): boolean => {
      if (!AppState.settings.webBackPressHome && this.rawfileName === '') {
        try {
          if (this.controller.accessBackward()) {
            this.controller.backward();
            return true;
          }
        } catch (_e) { /* ignore */ }
      }
      return false;
    })
  }
}
