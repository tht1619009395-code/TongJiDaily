
import { webview } from '@kit.ArkWeb';
import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import { picker, fileUri } from  '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { WantAbility } from '../utils/WantAbility';
import PasswordDialog from '../view/PasswordDialog';
import accountInfoProvider from '../utils/Encryption';
import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import { MultiPageMenu, webName } from '../view/MultiPageMenu';
import { fillInformationJS } from '../utils/tools';
import UnifiedPreferences, { PASSWORD_KEY, REMIND_KEY, UID_KEY} from '../utils/UnifyPreference';
import { DESKTOP_MODE, MOBILE_MODE, TABLET_MODE, DESKTOP_UA, MOBILE_UA, TABLET_UA } from '../constants/UserAgent';
import { deviceType, hostContext } from '../constants/BasicConstants';
import { openPermissionSetting, regainPermission, PermissionRequestState } from '../utils/PermissionManager';
import { SimpleLink } from '../constants/Links';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { HdsSnackBar, SnackBarOperationType } from '@kit.UIDesignKit';

const desktopUrl: string[] = ['https://1.tongji.edu.cn', 'https://canvas.tongji.edu.cn']; // 需要默认访问桌面版站点时使用
const autoJumpUrl: string[] = ['https://1.tongji.edu.cn/myCourses', 'https://1.tongji.edu.cn/myExams', 'https://1.tongji.edu.cn/myGrades'];

function extractDisplayHost(rawUrl: ResourceStr | undefined): string {
  if (!rawUrl) {
    return '';
  }
  if (typeof rawUrl !== 'string') {
    return '本地离线文档';
  }
  if (rawUrl.startsWith('resource://')) {
    return '本地离线文档';
  }
  const match = rawUrl.match(/^https?:\/\/([^/?#]+)/i);
  return match && match[1] ? match[1] : rawUrl;
}

let eachDownloadPercent = new Map<string, number>();

@Builder
export function WebBuilder(name: string, param?: SimpleLink) {
  if (param)
    Webview({ title: param.title, url: param.url });
  else
    Webview();
}

@Entry
@Component
struct Webview {
  webviewController: webview.WebviewController = new webview.WebviewController();
  downloadDelegate: webview.WebDownloadDelegate = new webview.WebDownloadDelegate();
  @State uaMode: number = MOBILE_MODE;
  title: ResourceStr = '';
  url: ResourceStr = '';
  webBackPress: boolean = UnifiedPreferences.getBoolSync('webBackPress', true);
  @State loadingProgress: number = 0;
  @State hasFirstContent: boolean = false;
  @State isLoadingPage: boolean = true;
  @State currentHost: string = '';
  @State pageTitle: string = '';
  @State downloadPercent: number = 100;
  @State downloadItemNum: number = 0;
  @State downloadItemTotal: number = 0;

  private webAccent(): string {
    if (BackgroundImage.darkMode && BackgroundImage.themeColor === 0) {
      return '#5CA4FF';
    }
    return presetColor[BackgroundImage.themeColor].accentColor;
  }

  private loadingStageText(): string {
    if (this.loadingProgress < 25) {
      return '正在建立安全连接...';
    }
    if (this.loadingProgress < 65) {
      return '正在加载页面资源...';
    }
    return '即将渲染完成...';
  }
  haveJumped: boolean = true;
  // @State infoProvider: accountInfoProvider = new accountInfoProvider();
  haveTriedLogin: boolean = false;
  dialogController: CustomDialogController = new CustomDialogController({
    builder: PasswordDialog({
      isFromSetting: false,
      onConfirm: () => { this.webviewController.runJavaScript(fillInformationJS, (error, result) => {}); },
    }),
    autoCancel: true
  })
  tmpDialogController: undefined;

  aboutToDisappear() {
    // 仅当最后一个 Webview 页面销毁（已无打开的网页）时才恢复全屏前的导航模式，
    // 避免多页面共存时关闭其中一个意外退出全屏
    if (this.savedSizeMode !== -1 && webName.length === 0) {
      this.adaptSplit = this.savedSizeMode as NavigationMode;
      this.savedSizeMode = -1;
    }
  }

  showMessage(message: string | ResourceStr, duration: number) {
    try {
      this.getUIContext().getPromptAction().showToast({
        message: message,
        duration: duration
      });
    } catch (error) {
      console.error(`ShowToast ERROR: [${error.name}] ${error.message}`);
    }
  }

  @StorageLink('isSplit')isSplit: NavigationMode = NavigationMode.Auto;
  // 导航模式偏好：临时改写此值即可让当前页面在全屏/分栏间切换（Index 的 .mode() 绑定此键）
  @StorageLink('adaptSplit') adaptSplit: NavigationMode = NavigationMode.Auto;
  // 临时全屏前记录的导航模式（全局共享，-1 表示未处于临时全屏）：
  // 多个 Webview 页面共存时需统一读取，故用 @StorageLink 而非实例字段，避免各页面状态不一致
  @StorageLink('webFullScreenSavedMode') savedSizeMode: number = -1;
  @State allowSysOpen: boolean = true;
  @Builder WebviewMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.page_forward'), startIcon: $r('app.media.forth')})
        .parallelGesture(
          GestureGroup(
            GestureMode.Exclusive,
            TapGesture({ count: 1 })
              .onAction(() => {
                if (this.webviewController.accessForward()) {
                  this.webviewController.forward();
                } else {
                  this.showMessage($r('app.string.already_last_page'), 500);
                }
              }),
            LongPressGesture()
              .onAction(() => {
                if (this.webviewController.accessForward()) {
                  let i: number = 1;
                  while (this.webviewController.accessStep(i))
                    i++;
                  this.webviewController.backOrForward(i - 1);
                } else {
                  this.showMessage($r('app.string.already_last_page'), 500);
                }
              })
          )
        )

      MenuItem({ content: $r('app.string.switch_page'), builder: MultiPageMenu(this.pathStack),
        startIcon: $r('app.media.switch_page'), endIcon: $r('sys.media.ohos_ic_public_arrow_right') })

      MenuItem({ content: $r('app.string.switch_ua'), builder: this.changeUAMenu(),
        startIcon: this.uaMode === MOBILE_MODE ? $r('app.media.mobile') : (this.uaMode === TABLET_MODE ? $r('app.media.tablet') : $r('app.media.desktop')),
        endIcon: $r('sys.media.ohos_ic_public_arrow_right') })

      MenuItem({ content: $r('app.string.open_file_manager'), startIcon: $r('app.media.folder_badge_eye') })
        .onClick(() => {
          hostContext().openLink(
            'filemanager://openDirectory', {
              parameters: {
                'fileUri': 'file://docs/storage/Users/currentUser/Download/com.tongji.daily'
              }
            }
          );
        })

      MenuItem({
        content: this.savedSizeMode !== -1
          ? $r('app.string.switch_to_split')
          : $r('app.string.switch_to_full_screen'),
        startIcon: this.savedSizeMode !== -1
          ? $r('app.media.arrow_down_right_and_arrow_up_left')
          : $r('app.media.arrow_up_left_and_arrow_down_right')
      })
        .enabled(this.isSplit === NavigationMode.Split || this.savedSizeMode !== -1)
        .onClick(() => {
          if (this.savedSizeMode !== -1) {
            // 已在临时全屏：恢复进入前的导航模式，退出全屏
            this.adaptSplit = this.savedSizeMode as NavigationMode;
            this.savedSizeMode = -1;
          } else {
            // 未在全屏：记录当前模式并临时切换为单栏堆叠，使本页面直接占满全屏
            this.savedSizeMode = this.adaptSplit as number;
            this.adaptSplit = NavigationMode.Stack;
          }
        })

      MenuItem({ content: $r('app.string.trim_memory'), startIcon: $r('app.media.storage') })
        .onClick(() => {
          try {
            // 设置当前内存压力等级为适中，释放少量内存
            webview.WebviewController.trimMemoryByPressureLevel(webview.PressureLevel.MEMORY_PRESSURE_LEVEL_MODERATE);
            this.showMessage($r('app.string.clear_success'), 500);
          } catch (error) {
            console.error(`ErrorCode: ${(error as BusinessError).code},  Message: ${(error as BusinessError).message}`);
          }
        })

      MenuItem({ content: $r('app.string.share'), startIcon: $r('app.media.share') })
        .onClick(() => {
          const webTitle = this.webviewController.getTitle();
          const webUrl = this.webviewController.getUrl();
          const shareData = new systemShare.SharedData({
            utd: uniformTypeDescriptor.UniformDataType.HYPERLINK,
            content: webUrl,
            title: webTitle,
            description: '分享链接'
          });
          shareData.addRecord({
            utd: uniformTypeDescriptor.UniformDataType.TEXT,
            content: `我通过同济绳网向你分享了一个网址：[${webTitle}](${webUrl})`,
            title: webTitle,
            description: '分享链接'
          });
          const shareController = new systemShare.ShareController(shareData);
          shareController.show(hostContext(), {
            selectionMode: systemShare.SelectionMode.SINGLE,
            previewMode: systemShare.SharePreviewMode.DETAIL,
          }).then(() => {
            console.info('ShareController show success.');
          }).catch((error: BusinessError) => {
            console.error(`ShareController show error. code: ${error.code}, message: ${error.message}`);
          });
        })

      MenuItem({ content: $r('app.string.help'), startIcon: $r('app.media.questionmark_circle')})
        .onClick(() => {
          this.pathStack.pushPath({ name: 'Help' });
        })
    }
    // .subMenuExpandingMode(SubMenuExpandingMode.STACK_EXPAND)
  }

  @Builder changeUAMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.visit_desktop_ua'), startIcon: $r('app.media.desktop'),
        endIcon: (this.uaMode == DESKTOP_MODE ? $r('app.media.checkmark') : undefined) })
        .onClick(() => {
          this.webviewController.setCustomUserAgent(DESKTOP_UA);
          this.webviewController.refresh();
          this.uaMode = DESKTOP_MODE;
        })
      MenuItem({ content: $r('app.string.visit_mobile_ua'), startIcon: $r('app.media.mobile'),
        endIcon: (this.uaMode == MOBILE_MODE ? $r('app.media.checkmark') : undefined) })
        .onClick(() => {
          this.webviewController.setCustomUserAgent(MOBILE_UA);
          this.webviewController.refresh();
          this.uaMode = MOBILE_MODE;
        })
      MenuItem({ content: $r('app.string.visit_tablet_ua'), startIcon: $r('app.media.tablet'),
        endIcon: (this.uaMode == TABLET_MODE ? $r('app.media.checkmark') : undefined) })
        .onClick(() => {
          this.webviewController.setCustomUserAgent(TABLET_UA);
          this.webviewController.refresh();
          this.uaMode = TABLET_MODE;
        })
    }
  }

  @State loadError: string = '';
  pathStack: NavPathStack = new NavPathStack();
  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Web({ src: this.url, controller: this.webviewController })
          .javaScriptProxy({
            object: accountInfoProvider,
            name: "infoProvider",
            methodList: ["getUID", "getPassword"],
            controller: this.webviewController,
            asyncMethodList: []
          })
          .domStorageAccess(true)
          .databaseAccess(true)
          .fileAccess(true)
          .imageAccess(true)
          .onlineImageAccess(true)
          .javaScriptAccess(true)
          .mixedMode(MixedMode.All)
          .multiWindowAccess(true)
          .width('100%')
          .height('100%')
          .backgroundColor(BackgroundImage.pageBgColor)
          .darkMode(WebDarkMode.Auto)
          .forceDarkAccess(true)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
          .onWindowNew((event) => {
            // 承接同济一网通办 / 一卡通 / 图书馆等站点中的 target="_blank" 与 window.open 跳转
            if (event) {
              event.handler.setWebController(null);
              if (event.targetUrl && event.targetUrl.trim() !== '') {
                this.isLoadingPage = true;
                this.loadingProgress = 10;
                this.webviewController.loadUrl(event.targetUrl);
              }
            }
          })
          .onPageBegin((event) => {
            let activeUrl = '';
            try {
              activeUrl = (event && typeof event.url === 'string' && event.url !== '')
                ? event.url
                : (this.webviewController.getUrl() || '');
            } catch (_err) {
              activeUrl = '';
            }
            if (!activeUrl || activeUrl.startsWith("resource://") || typeof this.url !== 'string')
              this.allowSysOpen = false;
            else
              this.allowSysOpen = true;
            this.currentHost = activeUrl !== '' ? extractDisplayHost(activeUrl) : extractDisplayHost(this.url);
            this.isLoadingPage = true;
            this.loadError = '';
            if (!this.haveJumped && typeof this.url === 'string') { // 不在白名单中的网站已在 aboutToAppear 中设置不跳转
              if (activeUrl.startsWith('https://1.tongji.edu.cn/workbench')) {
                this.webviewController.loadUrl(this.url);
                this.haveJumped = true;
              }
            }
          })
          .onFirstContentfulPaint(() => {
            this.hasFirstContent = true;
          })
          .onTitleReceive((event) => {
            if (event && event.title && event.title.trim() !== '' && !event.title.startsWith('http')) {
              this.pageTitle = event.title.trim();
            }
          })
          .onPageEnd(() => {
            this.hasFirstContent = true;
            this.isLoadingPage = false;
            let currentUrl = '';
            try {
              currentUrl = this.webviewController.getUrl() || '';
            } catch (_err) {
              currentUrl = '';
            }
            if (currentUrl) {
              this.currentHost = extractDisplayHost(currentUrl);
            }
            if (!this.haveTriedLogin && (currentUrl.includes('iam.tongji.edu.cn') || currentUrl.includes('ids.tongji.edu.cn'))) {
              this.haveTriedLogin = true;
              if (!(UnifiedPreferences.hasSync(UID_KEY) && UnifiedPreferences.hasSync(PASSWORD_KEY))
                && UnifiedPreferences.getBoolSync(REMIND_KEY, true)) {
                this.dialogController.open();
              } else {
                this.webviewController.runJavaScript(fillInformationJS, (error, result) => {});
              }
            }
          })
          .onLoadIntercept((event) => {
            if (event) {
              let uri: string = event.data.getRequestUrl();
              if (uri.startsWith('mailto:')) {
                WantAbility.SendEmail(hostContext(), uri);
                return true;
              } else if (uri.indexOf('tel:') === 0) {
                WantAbility.MakeCall(uri.substring(4));
                return true;
              }
            }
            return false;
          })
          .onErrorReceive((event) => {
            // Only handle loading errors of the main framework to avoid duplicate processing of errors in sub-resources
            if (event && event.request.isMainFrame()) {
              this.hasFirstContent = true;
              this.isLoadingPage = false;
              this.loadError = event.error.getErrorInfo();
            }
          })
          .onProgressChange((event) => {
            this.loadingProgress = event.newProgress;
            if (event.newProgress >= 75) {
              this.hasFirstContent = true;
            }
            if (event.newProgress >= 100) {
              this.isLoadingPage = false;
            }
          })
          .onControllerAttached(() => {
            if (typeof this.url === 'string' && desktopUrl.includes(this.url)) {
              this.webviewController.setCustomUserAgent(DESKTOP_UA);
              this.uaMode = DESKTOP_MODE;
            } else {
              switch(UnifiedPreferences.getNumberSync('UAMode', deviceType === 'phone' ? 1 : (deviceType === 'tablet' ? 2 : 0))) {
                case 0:
                  this.webviewController.setCustomUserAgent(DESKTOP_UA);
                  this.uaMode = DESKTOP_MODE;
                  break;
                case 1:
                  this.webviewController.setCustomUserAgent(MOBILE_UA);
                  this.uaMode = MOBILE_MODE;
                  break;
                case 2:
                  this.webviewController.setCustomUserAgent(TABLET_UA);
                  this.uaMode = TABLET_MODE;
                  break;
              }
            }
            try {
              this.downloadDelegate.onBeforeDownload((webDownloadItem: webview.WebDownloadItem) => {
                this.downloadItemNum++;
                this.downloadItemTotal++;
                getDownloadPathFromPicker().then((downloadPath) => {
                  webDownloadItem.start(downloadPath + '/' + webDownloadItem.getSuggestedFileName());
                });
              })
              this.downloadDelegate.onDownloadUpdated((webDownloadItem: webview.WebDownloadItem) => {
                eachDownloadPercent.set(webDownloadItem.getGuid(), webDownloadItem.getPercentComplete());
                this.downloadPercent = 0;
                if (this.downloadItemTotal !== 0)
                  for (const value of eachDownloadPercent.values())
                    this.downloadPercent += value / this.downloadItemTotal;
                // 下载速度：console.info("download update speed: " + webDownloadItem.getCurrentSpeed())
              })
              this.downloadDelegate.onDownloadFailed((webDownloadItem: webview.WebDownloadItem) => {
                this.getUIContext().getPromptAction().showToast({ message: $r('app.string.download_failed_s', webDownloadItem.getLastErrorCode()) })
              })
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
                          hostContext().openLink('filemanager://openDirectory', { parameters: { 'fileUri': 'file://docs' + webDownloadItem.getFullPath() } });
                        } catch (paramError) {
                          console.error(`Failed to start link. Code is ${paramError.code}, message is ${paramError.message}`);
                        }
                      }
                    }
                  );
                }
              })
              this.webviewController.setDownloadDelegate(this.downloadDelegate);
            } catch (error) {
              console.error(`ErrorCode: ${(error as BusinessError).code},  Message: ${(error as BusinessError).message}`);
            }
          })
          .onAlert((event) => {
            if (event) {
              this.getUIContext().showAlertDialog({
                title: $r('app.string.web_dialog_alert_from', event.url),
                message: event.message,
                autoCancel: true,
                alignment: DialogAlignment.Center,
                gridCount: 4,
                primaryButton: {
                  value: $r('app.string.cancel'),
                  action: () => { event.result.handleCancel(); }
                },
                secondaryButton: {
                  enabled: true,
                  defaultFocus: true,
                  style: DialogButtonStyle.HIGHLIGHT,
                  value: $r('app.string.ok'),
                  action: () => { event.result.handleConfirm(); }
                },
                cancel: () => { event.result.handleCancel(); },
                onWillDismiss: (dismissDialogAction: DismissDialogAction) => {
                  if (dismissDialogAction.reason === DismissReason.PRESS_BACK || dismissDialogAction.reason === DismissReason.TOUCH_OUTSIDE) {
                    dismissDialogAction.dismiss();
                    event.result.handleCancel();
                  }
                }
              });
            }
            return true;
          })
          .onConfirm((event) => {
            if (event) {
              this.getUIContext().showAlertDialog({
                title: $r('app.string.web_dialog_message_from', event.url),
                message: event.message,
                autoCancel: true,
                alignment: DialogAlignment.Center,
                gridCount: 4,
                primaryButton: {
                  value: $r('app.string.cancel'),
                  action: () => { event.result.handleCancel(); }
                },
                secondaryButton: {
                  enabled: true,
                  defaultFocus: true,
                  style: DialogButtonStyle.HIGHLIGHT,
                  value: $r('app.string.ok'),
                  action: () => { event.result.handleConfirm(); }
                },
                cancel: () => { event.result.handleCancel(); },
                onWillDismiss: (dismissDialogAction: DismissDialogAction) => {
                  if (dismissDialogAction.reason === DismissReason.PRESS_BACK || dismissDialogAction.reason === DismissReason.TOUCH_OUTSIDE) {
                    dismissDialogAction.dismiss();
                    event.result.handleCancel();
                  }
                }
              })
            }
            return true;
          })
          .onPrompt((event) => {
            if (event) {
              this.getUIContext().showAlertDialog({
                title: $r('app.string.web_dialog_message_from', event.url),
                message: event.message + "\n󰊗此处应有输入框，但是我们没有在学校网站碰到过需要输入框的消息，因此没做（滑稽）。如果你不幸遇到了，在󰁡菜单中选择「在系统浏览器中打开」，并稍后通过「关于」页面的联系方式向我们反馈。",
                autoCancel: true,
                alignment: DialogAlignment.Center,
                gridCount: 4,
                primaryButton: {
                  value: $r('app.string.cancel'),
                  action: () => { event.result.handleCancel(); }
                },
                secondaryButton: {
                  enabled: true,
                  defaultFocus: true,
                  style: DialogButtonStyle.HIGHLIGHT,
                  value: $r('app.string.ok'),
                  action: () => { event.result.handleCancel(); }
                },
                cancel: () => { event.result.handleCancel(); },
                onWillDismiss: (dismissDialogAction: DismissDialogAction) => {
                  if (dismissDialogAction.reason === DismissReason.PRESS_BACK || dismissDialogAction.reason === DismissReason.TOUCH_OUTSIDE) {
                    dismissDialogAction.dismiss();
                    event.result.handleCancel();
                  }
                }
              })
            }
            return true;
          })
          .onGeolocationShow(async (event) => {
            if (event) {
              // 应用级定位权限是Web定位的前提：未授权先拉起系统授权弹窗，被"禁止后不再询问"时提示用户前往设置
              const state = await regainPermission(hostContext(), ["ohos.permission.APPROXIMATELY_LOCATION"]);
              if (state === PermissionRequestState.GRANTED) {
                this.askLocation(event);
              } else if (state === PermissionRequestState.BLOCKED) {
                this.locationPermissionBlocked(event);
              } else {
                event.geolocation.invoke(event.origin, false, false);
              }
            }
          })

        // 首屏沉浸式同济蓝加载过渡页（首屏绘制前覆盖白屏，绘制完成丝滑淡出）
        if (!this.hasFirstContent && this.loadError === '') {
          Column({ space: 18 }) {
            Column({ space: 16 }) {
              Stack() {
                Column()
                  .width(74)
                  .height(74)
                  .borderRadius(37)
                  .backgroundColor(BackgroundImage.darkMode ? '#225CA4FF' : '#120B4EA2')
                Column()
                  .width(56)
                  .height(56)
                  .borderRadius(28)
                  .backgroundColor(BackgroundImage.darkMode ? '#335CA4FF' : '#1E0B4EA2')
                LoadingProgress()
                  .width(36)
                  .height(36)
                  .color(this.webAccent())
              }
              .width(74)
              .height(74)

              Column({ space: 8 }) {
                Text(this.pageTitle !== '' ? this.pageTitle : (this.title ? this.title : '正在打开校园服务'))
                  .fontSize(18)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.normal_text'))
                  .textAlign(TextAlign.Center)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })

                Row({ space: 6 }) {
                  Circle({ width: 6, height: 6 })
                    .fill('#22C55E')
                  Text(this.currentHost !== '' ? this.currentHost : extractDisplayHost(this.url))
                    .fontSize(12)
                    .fontColor(this.webAccent())
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .borderRadius(12)
                .backgroundColor(BackgroundImage.darkMode ? '#1F5CA4FF' : '#120B4EA2')
              }
              .alignItems(HorizontalAlign.Center)
              .width('100%')

              Column({ space: 8 }) {
                Progress({ value: Math.max(this.loadingProgress, 8), total: 100, type: ProgressType.Linear })
                  .width('100%')
                  .height(4)
                  .color(this.webAccent())
                  .backgroundColor(BackgroundImage.darkMode ? '#295CA4FF' : '#1A0B4EA2')
                  .style({ strokeWidth: 4, strokeRadius: 2, enableSmoothEffect: true })

                Row() {
                  Text(this.loadingStageText())
                    .fontSize(12)
                    .fontColor($r('app.color.transparent_text'))
                    .layoutWeight(1)
                  Text(`${Math.min(Math.max(this.loadingProgress, 8), 99)}%`)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.webAccent())
                }
                .width('100%')
              }
              .width('100%')
              .margin({ top: 4 })
            }
            .width('84%')
            .constraintSize({ maxWidth: 340 })
            .padding({ left: 24, right: 24, top: 28, bottom: 24 })
            .borderRadius(24)
            .backgroundColor($r('app.color.grid_background'))
            .shadow(ShadowStyle.OUTER_DEFAULT_SM)

            Text('同济绳网 · 校园安全浏览')
              .fontSize(11)
              .fontColor($r('app.color.transparent_text'))
              .opacity(0.75)
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .backgroundColor($r('app.color.normal_background'))
          .transition(TransitionEffect.OPACITY.animation({ duration: 220, curve: Curve.EaseOut }))
        }

        // 网络加载异常卡片（同济蓝现代卡片风）
        if (this.loadError !== '') {
          Column() {
            Column({ space: 14 }) {
              Stack() {
                Image($r('app.media.info_circle'))
                  .width(28)
                  .height(28)
                  .fillColor($r('app.color.red'))
              }
              .width(56)
              .height(56)
              .borderRadius(28)
              .backgroundColor('#1AE84026')

              Text($r('app.string.network_error'))
                .fontWeight(FontWeight.Bold)
                .fontSize(19)
                .fontColor($r('app.color.normal_text'))

              Column({ space: 4 }) {
                if (this.currentHost !== '') {
                  Text(this.currentHost)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.webAccent())
                    .textAlign(TextAlign.Center)
                }
                Text($r('app.string.network_error_explain', this.loadError))
                  .fontSize(12)
                  .lineHeight(18)
                  .fontColor($r('app.color.transparent_text'))
                  .textAlign(TextAlign.Center)
              }
              .width('100%')
              .padding(12)
              .borderRadius(12)
              .backgroundColor($r('app.color.normal_background'))

              Row({ space: 10 }) {
                Button($r('app.string.back_to_last_page'))
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .fontColor(this.webAccent())
                  .height(40)
                  .layoutWeight(1)
                  .borderRadius(20)
                  .onClick(() => {
                    if (this.webviewController.accessBackward()) {
                      this.webviewController.backward();
                    } else {
                      this.webviewController.terminateRenderProcess();
                      this.pathStack.pop();
                    }
                  })
                Button($r('app.string.refresh'))
                  .fontColor(Color.White)
                  .backgroundColor(Color.Transparent)
                  .linearGradient({
                    angle: 90,
                    colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
                  })
                  .height(40)
                  .layoutWeight(1)
                  .borderRadius(20)
                  .onClick(() => {
                    this.loadError = '';
                    this.hasFirstContent = false;
                    this.isLoadingPage = true;
                    this.loadingProgress = 10;
                    this.webviewController.refresh();
                  })
              }
              .width('100%')

              Button($r('app.string.close_this_hint'))
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .fontSize(13)
                .fontColor($r('app.color.transparent_text'))
                .onClick(() => {
                  this.loadError = '';
                  this.getUIContext().getPromptAction().showToast({ message: $r('app.string.after_close') });
                })
            }
            .width('86%')
            .constraintSize({ maxWidth: 360 })
            .padding({ left: 22, right: 22, top: 26, bottom: 18 })
            .borderRadius(22)
            .backgroundColor($r('app.color.grid_background'))
            .shadow(ShadowStyle.OUTER_DEFAULT_SM)
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .backgroundColor($r('app.color.normal_background'))
        }

        // 顶部极细同济蓝渐变加载条
        if (this.loadingProgress > 0 && this.loadingProgress < 100) {
          Row()
            .width(`${this.loadingProgress}%`)
            .height(3)
            .borderRadius({ topRight: 2, bottomRight: 2 })
            .linearGradient({
              angle: 90,
              colors: [['#2078F0', 0.0], ['#5CA4FF', 1.0]]
            })
            .animation({ duration: 200, curve: Curve.EaseOut })
        }

        // 页内跳转轻量化悬浮胶囊 & 文件下载状态胶囊（不遮挡主体内容）
        Row() {
          Blank()

          Row({ space: 8 }) {
            if (this.hasFirstContent && this.isLoadingPage && this.loadingProgress > 0 && this.loadingProgress < 100 && this.loadError === '') {
              Row({ space: 6 }) {
                LoadingProgress()
                  .width(16)
                  .height(16)
                  .color(this.webAccent())
                Text(`加载中 ${this.loadingProgress}%`)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.webAccent())
              }
              .height(30)
              .padding({ left: 10, right: 12 })
              .borderRadius(15)
              .backgroundColor($r('app.color.grid_background'))
              .shadow(ShadowStyle.OUTER_DEFAULT_XS)
              .transition(TransitionEffect.OPACITY.animation({ duration: 180, curve: Curve.EaseOut }))
            }

            if (this.downloadItemTotal !== 0) {
              Row({ space: 6 }) {
                Text($r('app.string.downloading_d', this.downloadItemNum))
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.webAccent())
                Progress({ value: this.downloadPercent, total: 100, type: ProgressType.Ring })
                  .color(this.webAccent())
                  .style({ strokeWidth: 3, enableScanEffect: true })
                  .width(22)
                  .height(22)
              }
              .height(32)
              .backgroundColor($r('app.color.grid_background'))
              .borderRadius(16)
              .padding({ left: 12, right: 8 })
              .shadow(ShadowStyle.OUTER_DEFAULT_XS)
            }
          }
        }
        .alignItems(VerticalAlign.Top)
        .width('100%')
        .padding({ left: 12, top: 10, right: 12 })
        .hitTestBehavior(HitTestMode.None)
      }
      .layoutWeight(1)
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
      this.currentHost = extractDisplayHost(this.url);
      if (typeof this.title === 'string') {
        this.pageTitle = this.title;
      }
      if (typeof this.url !== 'string') {
        this.allowSysOpen = false;
      }
      if (typeof this.url === 'string' && autoJumpUrl.includes(this.url))
        this.haveJumped = false;
    })
    .onBackPressed(() => {
      if (this.webviewController.accessStep(-1) && !this.webBackPress) {
        this.webviewController.backward();
        return true;
      } else {
        webName.pop();
        return false;
      }
    })
  }

  @Builder customTitle() {
    Row({ space: 6 }) {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.close'))
          .height(22)
          .draggable(false)
      }
      .height(40)
      .width(40)
      .onClick(() => {
        webName.pop();
        this.webviewController.terminateRenderProcess();
        this.pathStack.pop();
      })

      Column({ space: 1 }) {
        Text(this.pageTitle !== '' ? this.pageTitle : this.title)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.normal_text'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.currentHost !== '') {
          Text(this.currentHost)
            .fontSize(11)
            .fontColor($r('app.color.transparent_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.back'))
          .height(22)
          .draggable(false)
      }
      .height(40)
      .width(40)
      .parallelGesture(
        GestureGroup(
          GestureMode.Exclusive,
          TapGesture({ count: 1 })
            .onAction(() => {
              if (this.webviewController.accessBackward()) {
                this.webviewController.backward();
              } else {
                this.showMessage($r('app.string.already_first_page'), 500);
              }
            }),
          LongPressGesture()
            .onAction(() => {
              if (this.webviewController.accessBackward()) {
                let i: number = -1;
                while (this.webviewController.accessStep(i))
                  i--;
                this.webviewController.backOrForward(i + 1);
              } else {
                this.showMessage($r('app.string.already_first_page'), 500);
              }
            })
        )
      )

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.refresh'))
          .height(22)
          .draggable(false)
      }
      .height(40)
      .width(40)
      .onClick(() => {
        if (this.loadError !== '') {
          this.loadError = '';
          this.hasFirstContent = false;
        }
        this.isLoadingPage = true;
        this.loadingProgress = 10;
        this.webviewController.refresh();
      })

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.more_opinion'))
          .height(22)
          .draggable(false)
      }
      .bindMenu(this.WebviewMenu())
      .height(40)
      .width(40)
    }
    .padding({ left: 12, right: 12 })
    // .alignItems(VerticalAlign.Center)
    .height(56)
    .width('100%')
  }

  askLocation(event: OnGeolocationShowEvent) {
    let answered = false;
    const answer = (allow: boolean) => {
      if (answered)
        return;
      answered = true;
      // invoke的第三个参数表示是否记住当前弹窗的选择状态，如果传入true，则下次不再弹出对话框
      event.geolocation.invoke(event.origin, allow, false);
    };
    this.getUIContext().showAlertDialog({
      title: $r('app.string.location_permission_title'),
      message: $r('app.string.ask_location_permission', event.origin),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      gridCount: 4,
      primaryButton: {
        value: $r('app.string.no'),
        action: () => answer(false)
      },
      secondaryButton: {
        enabled: true,
        defaultFocus: true,
        style: DialogButtonStyle.HIGHLIGHT,
        value: $r('app.string.yes'),
        action: () => answer(true)
      },
      cancel: () => answer(false),
      onWillDismiss: (dismissDialogAction: DismissDialogAction) => {
        if (dismissDialogAction.reason === DismissReason.PRESS_BACK || dismissDialogAction.reason === DismissReason.TOUCH_OUTSIDE) {
          dismissDialogAction.dismiss();
          answer(false);
        }
      }
    });
  }

  locationPermissionBlocked(event: OnGeolocationShowEvent) {
    let denied = false;
    const deny = () => {
      if (denied)
        return;
      denied = true;
      event.geolocation.invoke(event.origin, false, false);
    };
    this.getUIContext().showAlertDialog({
      title: $r('app.string.location_permission_title'),
      message: $r('app.string.need_location_permission'),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      gridCount: 4,
      primaryButton: {
        value: $r('app.string.cancel'),
        action: () => deny()
      },
      secondaryButton: {
        enabled: true,
        defaultFocus: true,
        style: DialogButtonStyle.HIGHLIGHT,
        value: $r('app.string.goto_system_settings'),
        action: () => {
          openPermissionSetting(hostContext(), ["ohos.permission.APPROXIMATELY_LOCATION"]).then((granted: boolean) => {
            if (granted)
              this.askLocation(event);
            else
              deny();
          });
        }
      },
      cancel: () => deny(),
      onWillDismiss: (dismissDialogAction: DismissDialogAction) => {
        if (dismissDialogAction.reason === DismissReason.PRESS_BACK || dismissDialogAction.reason === DismissReason.TOUCH_OUTSIDE) {
          dismissDialogAction.dismiss();
          deny();
        }
      }
    });
  }
}


function getDownloadPathFromPicker(): Promise<string> {
  return new Promise<string>(resolve => {
    try {
      const documentSaveOptions = new picker.DocumentSaveOptions();
      documentSaveOptions.pickerMode = picker.DocumentPickerMode.DOWNLOAD;
      const documentPicker = new picker.DocumentViewPicker();
      documentPicker.save(documentSaveOptions).then(async (documentSaveResult: Array<string>) => {
        if (documentSaveResult.length <= 0) {
          resolve('');
          return;
        }
        const uriString = documentSaveResult[0];
        // console.log(uriString);
        if (!uriString) {
          resolve('');
          return;
        }
        const uri = new fileUri.FileUri(uriString);
        resolve(uri.path);
      }).catch((err: BusinessError) => {
        console.error(`ErrorCode: ${err.code},  Message: ${err.message}`);
        resolve('');
      });
    } catch (error) {
      resolve('');
    }
  })
}