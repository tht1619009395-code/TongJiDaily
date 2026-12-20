import { webview } from '@kit.ArkWeb';
import { WebPageParam } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import {
  parseExtractedCoursesJson,
  TONGJI_SCHEDULE_EXTRACT_JS
} from '../../core/tongji/TongjiScheduleParser';

const DESKTOP_UA: string =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36';
const MOBILE_UA: string =
  'Mozilla/5.0 (Linux; HarmonyOS 5.1; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36';

@Builder
export function CampusWebPageBuilder() {
  CampusWebPage()
}

@ComponentV2
export struct CampusWebPage {
  private pathStack: NavPathStack = new NavPathStack();
  private controller: webview.WebviewController = new webview.WebviewController();
  @Local pageTitle: string = '同济校园服务';
  @Local targetUrl: string = '';
  @Local rawfileName: string = '';
  @Local extractMode: 'none' | 'schedule' | 'exam' = 'none';
  @Local progress: number = 0;
  @Local isDesktopUa: boolean = false;
  @Local ready: boolean = false;

  private toast(msg: string): void {
    this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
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
          var u = document.querySelector('input[name="username"], input#username, input[type="text"]');
          var p = document.querySelector('input[name="password"], input#password, input[type="password"]');
          if (u && !u.value) {
            u.value = ${safeUid};
            u.dispatchEvent(new Event('input', { bubbles: true }));
          }
          if (p && !p.value) {
            p.value = ${safePwd};
            p.dispatchEvent(new Event('input', { bubbles: true }));
          }
        } catch(e) {}
      })();
    `;
    try {
      this.controller.runJavaScript(js);
    } catch (_e) {
      // ignore
    }
  }

  private async extractScheduleFromPage(): Promise<void> {
    try {
      const raw = await this.controller.runJavaScript(TONGJI_SCHEDULE_EXTRACT_JS);
      let jsonStr = raw;
      if (jsonStr.startsWith('"') && jsonStr.endsWith('"')) {
        jsonStr = JSON.parse(jsonStr) as string;
      }
      const courses = parseExtractedCoursesJson(jsonStr);
      if (courses.length === 0) {
        this.toast('未在当前页面识别到课表，请先登录 1 系统并打开「我的课表」页面');
        return;
      }
      AppState.replaceCourses(courses);
      this.toast(`成功提取并导入 ${courses.length} 条课程记录！`);
      this.pathStack.pop();
    } catch (_e) {
      this.toast('提取失败，请确认页面已加载完成');
    }
  }

  private toggleUa(): void {
    this.isDesktopUa = !this.isDesktopUa;
    try {
      this.controller.setCustomUserAgent(this.isDesktopUa ? DESKTOP_UA : MOBILE_UA);
      this.controller.refresh();
      this.toast(this.isDesktopUa ? '已切换为桌面版视图' : '已切换为手机版视图');
    } catch (_e) {
      // ignore
    }
  }

  build() {
    NavDestination() {
      Column() {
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
              .javaScriptAccess(true)
              .domStorageAccess(true)
              .mixedMode(MixedMode.All)
              .darkMode(WebDarkMode.Auto)
              .forceDarkAccess(true)
              .onProgressChange((ev) => {
                if (ev) {
                  this.progress = ev.newProgress;
                }
              })
              .onPageEnd((ev) => {
                this.progress = 100;
                if (ev && ev.url) {
                  this.tryAutofillTongjiIam(ev.url);
                }
              })
              .layoutWeight(1)
              .width('100%')
          }
        }

        if (this.extractMode === 'schedule') {
          Row({ space: 10 }) {
            Text('登录后打开「我的课表」即可一键提取')
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .layoutWeight(1)
            Button('提取本页课表')
              .height(38)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .backgroundColor($r('app.color.accent'))
              .onClick(() => { this.extractScheduleFromPage(); })
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 8, bottom: 14 })
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: { top: 0.6 }, color: $r('app.color.card_border') })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
    }
    .title(this.pageTitle)
    .menus(this.rawfileName === '' ? [
      {
        value: this.isDesktopUa ? '手机版' : '桌面版',
        action: () => { this.toggleUa(); }
      },
      {
        value: '刷新',
        action: () => {
          try {
            this.controller.refresh();
          } catch (_e) {
            // ignore
          }
        }
      }
    ] : [])
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const param = ctx.pathInfo.param as WebPageParam | undefined;
      if (param) {
        this.pageTitle = param.title || '同济校园服务';
        this.targetUrl = param.url || '';
        this.rawfileName = param.rawfile ?? '';
        this.extractMode = param.extractMode ?? 'none';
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
        } catch (_e) {
          // ignore
        }
      }
      return false;
    })
  }
}
