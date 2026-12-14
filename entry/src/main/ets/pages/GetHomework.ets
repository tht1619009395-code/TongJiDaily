import { webview } from '@kit.ArkWeb';
import { picker, fileUri } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { ExceptionPrompt, MarginType } from '@kit.ArkUI';
import { HdsSnackBar, SnackBarOperationType } from '@kit.UIDesignKit';
import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import { NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import PasswordDialog from '../view/PasswordDialog';
import accountInfoProvider from '../utils/Encryption';
import { fillInformationJS } from '../utils/tools';
import UnifiedPreferences, { PASSWORD_KEY, REMIND_KEY, UID_KEY } from '../utils/UnifyPreference';
import { addItem, getItems, TodoItem } from '../utils/TodoStorage';
import { hostContext } from '../constants/BasicConstants';
import { CanvasRawTodoItem, parseCanvasTodoItems } from '../utils/tongji/TongjiScheduleParser';

let eachDownloadPercent = new Map<string, number>();

/**
 * 同济 Canvas（canvas.tongji.edu.cn）作业抓取脚本：
 * 1. 若当前位于某个作业详情页，直接提取该作业标题、课程名、截止时间与说明；
 * 2. 否则调用同源 Canvas REST API `/api/v1/users/self/todo` 与 `/api/v1/users/self/upcoming_events`
 *    批量拉取当前登录账号的全部未完成作业 DDL。
 */
const CANVAS_HOMEWORK_EXTRACT_JS: string = `
(async () => {
  const collected = [];
  const seen = new Set();
  const pushItem = (title, courseName, description, dueAt, htmlUrl) => {
    const cleanTitle = (title || '').trim();
    if (!cleanTitle) return;
    const key = cleanTitle + '|' + (dueAt || '');
    if (seen.has(key)) return;
    seen.add(key);
    collected.push({
      title: cleanTitle,
      courseName: (courseName || '').trim(),
      description: (description || '').trim(),
      dueAt: dueAt || '',
      htmlUrl: htmlUrl || ''
    });
  };

  // 模式 1：当前页面是 Canvas 作业详情页 (/courses/<id>/assignments/<id>)
  const assignMatch = window.location.pathname.match(/^\\/courses\\/(\\d+)\\/assignments\\/(\\d+)/);
  if (assignMatch) {
    try {
      const resp = await fetch('/api/v1/courses/' + assignMatch[1] + '/assignments/' + assignMatch[2], { credentials: 'include' });
      if (resp.ok) {
        const a = await resp.json();
        const crumb = document.querySelector('#breadcrumbs li:nth-child(2) a, .ic-app-crumbs a');
        const plainDesc = (a.description || '').replace(/<[^>]+>/g, ' ').replace(/\\s+/g, ' ').trim();
        pushItem(a.name, crumb ? crumb.textContent : '', plainDesc, a.due_at || '', a.html_url || window.location.href);
        if (collected.length > 0) return JSON.stringify(collected);
      }
    } catch (e) {}
    const h1 = document.querySelector('h1.title, .assignment-title h1, h1');
    const crumb = document.querySelector('#breadcrumbs li:nth-child(2) a');
    if (h1) {
      pushItem(h1.textContent, crumb ? crumb.textContent : '', '', '', window.location.href);
      if (collected.length > 0) return JSON.stringify(collected);
    }
  }

  // 模式 2：批量拉取 Canvas 待办与近期截止作业
  try {
    const todoResp = await fetch('/api/v1/users/self/todo?per_page=50', { credentials: 'include' });
    if (todoResp.ok) {
      const todos = await todoResp.json();
      if (Array.isArray(todos)) {
        for (let i = 0; i < todos.length; i++) {
          const t = todos[i] || {};
          const a = t.assignment || {};
          const plainDesc = (a.description || '').replace(/<[^>]+>/g, ' ').replace(/\\s+/g, ' ').trim();
          pushItem(a.name || t.title || '', t.context_name || '', plainDesc, a.due_at || '', a.html_url || t.html_url || '');
        }
      }
    }
  } catch (e) {}

  try {
    const upResp = await fetch('/api/v1/users/self/upcoming_events?per_page=50', { credentials: 'include' });
    if (upResp.ok) {
      const events = await upResp.json();
      if (Array.isArray(events)) {
        for (let i = 0; i < events.length; i++) {
          const ev = events[i] || {};
          const a = ev.assignment || {};
          if (!a.name && !ev.title) continue;
          pushItem(a.name || ev.title || '', ev.context_name || '', '', a.due_at || ev.end_at || ev.start_at || '', a.html_url || ev.html_url || '');
        }
      }
    }
  } catch (e) {}

  return JSON.stringify(collected);
})()
`;

function unwrapJsJson(raw: string): string {
  const trimmed = raw.trim();
  if (trimmed.startsWith('"') && trimmed.endsWith('"')) {
    try {
      return String(JSON.parse(trimmed));
    } catch (_e) {
      return trimmed;
    }
  }
  return trimmed;
}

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
  @State downloadPercent: number = 100;
  @State downloadItemNum: number = 0;
  @State downloadItemTotal: number = 0;

  private toast(msg: ResourceStr): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
    } catch (_e) {
      // ignore
    }
  }

  /** 导入同济 Canvas 当前作业或一键批量同步 Canvas 待办作业到 TodoStorage（自动按标题+DDL去重） */
  importHomework(): void {
    const currentUrl = this.webviewController.getUrl();
    if (!currentUrl.includes('canvas.tongji.edu.cn')) {
      this.toast('请先完成同济统一身份认证登录，进入 Canvas 平台后再点击导入');
      return;
    }

    this.webviewController.runJavaScript(CANVAS_HOMEWORK_EXTRACT_JS, (error, result) => {
      if (error || !result) {
        this.toast($r('app.string.import_failed'));
        return;
      }
      try {
        const rawList = JSON.parse(unwrapJsJson(result)) as CanvasRawTodoItem[];
        const parsed = parseCanvasTodoItems(rawList);
        if (parsed.length === 0) {
          this.toast('未检测到未提交的 Canvas 作业，也可进入具体作业详情页后再点导入');
          return;
        }
        const existing = getItems();
        let addedCount = 0;
        for (let i = 0; i < parsed.length; i++) {
          const candidate: TodoItem = parsed[i];
          const duplicated = existing.some((ex: TodoItem): boolean =>
            ex.text === candidate.text && (ex.ddl ?? 0) === (candidate.ddl ?? 0)
          );
          if (!duplicated) {
            addItem(candidate);
            addedCount++;
          }
        }
        if (addedCount === 0) {
          this.toast(`检测到 ${parsed.length} 项 Canvas 作业，均已存在于待办列表中`);
        } else {
          this.toast(`成功从 Canvas 导入 ${addedCount} 项作业到待办`);
        }
      } catch (_e) {
        this.toast($r('app.string.import_failed'));
      }
    });
  }

  @Builder
  customTitle() {
    Row({ space: 6 }) {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.close'))
          .height(22)
          .draggable(false)
      }
      .height(40)
      .width(40)
      .onClick(() => {
        this.webviewController.terminateRenderProcess();
        this.pathStack.pop();
      })

      Text('导入 Canvas 作业')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.back'))
          .height(22)
          .draggable(false)
      }
      .height(40)
      .width(40)
      .onClick(() => {
        if (this.webviewController.accessBackward()) {
          this.webviewController.backward();
        } else {
          this.toast($r('app.string.already_first_page'));
        }
      })

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.refresh'))
          .height(22)
          .draggable(false)
      }
      .height(40)
      .width(40)
      .onClick(() => this.webviewController.refresh())

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.get'))
          .height(22)
          .draggable(false)
      }
      .height(40)
      .width(40)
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
        Web({ src: 'https://canvas.tongji.edu.cn', controller: this.webviewController })
          .javaScriptProxy({
            object: accountInfoProvider,
            name: 'infoProvider',
            methodList: ['getUID', 'getPassword'],
            controller: this.webviewController,
            asyncMethodList: []
          })
          .domStorageAccess(true)
          .javaScriptAccess(true)
          .width('100%')
          .height('100%')
          .darkMode(this.webAutoDarkMode ? WebDarkMode.Auto : WebDarkMode.Off)
          .forceDarkAccess(this.webAutoDarkMode)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
          .backgroundColor(BackgroundImage.blurLevel === undefined ? undefined : Color.Transparent)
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
        }

        ExceptionPrompt({
          options: {
            tip: '登录同济 Canvas 后，点右上角按钮可批量导入待办作业（或在作业详情页单独导入）',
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
          .height(4)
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
    .background(NavWallpaperBackdrop())
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
    .onBackPressed(() => {
      this.webviewController.terminateRenderProcess();
      return false;
    })
  }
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
