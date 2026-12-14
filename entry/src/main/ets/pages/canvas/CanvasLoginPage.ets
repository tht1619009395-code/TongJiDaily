import { webview } from '@kit.ArkWeb';
import BackgroundImage, { presetColor } from '../../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../../view/NavWallpaperBackdrop';
import accountInfoProvider from '../../utils/Encryption';
import { fillInformationJS } from '../../utils/tools';
import canvasAccountStore from '../../utils/canvas/CanvasAccountStore';
import {
  CANVAS_COOKIE_NAME,
  CANVAS_HOST,
  CANVAS_LOGIN_BOOTSTRAP_URL,
  normalizeCanvasCookie
} from '../../utils/canvas/CanvasSessionCookie';
import { verifyCanvasCookie } from '../../utils/canvas/CanvasSignInClient';

const MOBILE_LOGIN_UA: string =
  'Mozilla/5.0 (Linux; Android 13; SM-G998B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/139.0.0.0 Mobile Safari/537.36';
const DESKTOP_LOGIN_UA: string =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/139.0.0.0 Safari/537.36';

const DESKTOP_VIEWPORT_SPOOF_JS: string = `
(function() {
  try {
    Object.defineProperty(window, 'innerWidth', { get: function() { return 1920; }, configurable: true });
    Object.defineProperty(window, 'outerWidth', { get: function() { return 1920; }, configurable: true });
    Object.defineProperty(screen, 'width', { get: function() { return 1920; }, configurable: true });
    Object.defineProperty(screen, 'availWidth', { get: function() { return 1920; }, configurable: true });
  } catch (e) {}
})();
`;

@Builder
export function CanvasLoginBuilder(_name: string, _param?: Object) {
  CanvasLoginPage();
}

@Component
struct CanvasLoginPage {
  pathStack: NavPathStack = new NavPathStack();
  private webController: webview.WebviewController = new webview.WebviewController();

  @State desktopMode: boolean = false;
  @State statusTip: string = '正在加载同济统一身份认证（切换电脑版可显示微信扫码登录）';
  @State loadingProgress: number = 0;
  @State capturing: boolean = false;
  private visitedAuthProvider: boolean = false;
  private capturedSuccessfully: boolean = false;
  private pollTimer: number = -1;

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
    } catch (_e) {
      // ignore
    }
  }

  private clearPollTimer(): void {
    if (this.pollTimer !== -1) {
      clearTimeout(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  private applyUserAgentAndReload(): void {
    try {
      this.webController.setCustomUserAgent(this.desktopMode ? DESKTOP_LOGIN_UA : MOBILE_LOGIN_UA);
      this.webController.loadUrl(CANVAS_LOGIN_BOOTSTRAP_URL);
      this.statusTip = this.desktopMode
        ? '已切换电脑版 UA（支持同济 IAM 微信扫码登录）'
        : '已切换手机版 UA（适合账号密码登录）';
    } catch (error) {
      console.error(`CanvasLoginPage: switch UA failed: ${JSON.stringify(error)}`);
    }
  }

  private async tryCaptureCookie(manualTrigger: boolean): Promise<void> {
    if (this.capturing || this.capturedSuccessfully) {
      return;
    }
    this.capturing = true;
    try {
      const rawCookies: string = webview.WebCookieManager.fetchCookieSync(`https://${CANVAS_HOST}`);
      const normalized = normalizeCanvasCookie(rawCookies);
      if (normalized === '') {
        if (manualTrigger) {
          this.toast(`尚未检测到 ${CANVAS_COOKIE_NAME}，请先完成统一身份认证登录`);
        }
        return;
      }

      this.statusTip = '已检测到 Canvas 登录态，正在验证学号与姓名...';
      const verify = await verifyCanvasCookie(normalized);
      if (!verify.valid) {
        if (manualTrigger) {
          this.toast(verify.message);
        }
        this.statusTip = verify.message;
        return;
      }

      this.capturedSuccessfully = true;
      this.clearPollTimer();
      canvasAccountStore.addOrUpdateAccount(verify.displayName, normalized, verify.studentId, true);
      // 清除 WebView Cookie，方便下一次直接登录其他同学账号
      try {
        webview.WebCookieManager.clearAllCookiesSync();
      } catch (_e) {
        // ignore
      }
      this.toast(`登录并保存成功：${verify.displayName}`);
      this.pathStack.pop();
    } catch (error) {
      if (manualTrigger) {
        this.toast(`捕获失败：${JSON.stringify(error)}`);
      }
    } finally {
      this.capturing = false;
    }
  }

  private scheduleAutoCapture(attempt: number): void {
    this.clearPollTimer();
    if (this.capturedSuccessfully || attempt > 4) {
      return;
    }
    this.pollTimer = setTimeout(async () => {
      this.pollTimer = -1;
      await this.tryCaptureCookie(false);
      if (!this.capturedSuccessfully) {
        this.scheduleAutoCapture(attempt + 1);
      }
    }, attempt === 0 ? 1200 : 1500);
  }

  aboutToAppear(): void {
    try {
      webview.WebCookieManager.clearAllCookiesSync();
    } catch (_e) {
      // ignore
    }
  }

  aboutToDisappear(): void {
    this.clearPollTimer();
  }

  build() {
    NavDestination() {
      Column() {
        // 顶部提示与快捷控制条
        Row({ space: 8 }) {
          Text(this.statusTip)
            .fontSize(12)
            .fontColor($r('app.color.transparent_text'))
            .layoutWeight(1)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Button(this.desktopMode ? '切手机版' : '电脑版(微信扫码)')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .fontSize(12)
            .height(32)
            .onClick(() => {
              this.desktopMode = !this.desktopMode;
              this.applyUserAgentAndReload();
            })

          Button(this.capturing ? '捕获中' : '捕获凭证')
            .fontSize(12)
            .height(32)
            .fontColor(Color.White)
            .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
            .enabled(!this.capturing)
            .onClick(() => {
              this.tryCaptureCookie(true);
            })
        }
        .padding({ left: 12, right: 12, top: 8, bottom: 8 })
        .width('100%')
        .backgroundColor($r('app.color.grid_background'))

        if (this.loadingProgress > 0 && this.loadingProgress < 100) {
          Progress({ value: this.loadingProgress, total: 100, type: ProgressType.Linear })
            .width('100%')
            .height(2)
            .color(presetColor[BackgroundImage.themeColor].accentColor)
        }

        Web({ src: CANVAS_LOGIN_BOOTSTRAP_URL, controller: this.webController })
          .javaScriptProxy({
            object: accountInfoProvider,
            name: 'infoProvider',
            methodList: ['getUID', 'getPassword'],
            controller: this.webController,
            asyncMethodList: []
          })
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .backgroundColor(BackgroundImage.pageBgColor)
          .darkMode(WebDarkMode.Auto)
          .forceDarkAccess(true)
          .layoutWeight(1)
          .width('100%')
          .onControllerAttached(() => {
            try {
              this.webController.setCustomUserAgent(this.desktopMode ? DESKTOP_LOGIN_UA : MOBILE_LOGIN_UA);
            } catch (_e) {
              // ignore
            }
          })
          .onProgressChange((event) => {
            if (event) {
              this.loadingProgress = event.newProgress;
            }
          })
          .onPageEnd(() => {
            const currentUrl = this.webController.getUrl();
            if (this.desktopMode) {
              this.webController.runJavaScript(DESKTOP_VIEWPORT_SPOOF_JS, () => {});
            }
            if (currentUrl.includes('iam.tongji.edu.cn') || currentUrl.includes('ids.tongji.edu.cn')) {
              this.visitedAuthProvider = true;
              this.statusTip = '请在同济统一身份认证完成登录（完成后将自动回跳并捕获）';
              if (accountInfoProvider.hasCredentials()) {
                this.webController.runJavaScript(fillInformationJS, () => {});
              }
            } else if (currentUrl.includes(CANVAS_HOST)) {
              if (this.visitedAuthProvider) {
                this.statusTip = '已回跳 Canvas（页面提示课程不存在属正常现象），正在自动捕获 Cookie...';
                this.scheduleAutoCapture(0);
              }
            }
          })
      }
      .width('100%')
      .height('100%')
    }
    .title('同济统一身份认证登录', {
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .backButtonIcon($r('app.media.close'))
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}
