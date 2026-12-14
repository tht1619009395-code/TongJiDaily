import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { webview } from '@kit.ArkWeb';
import { hostContext } from '../../constants/BasicConstants';
import BackgroundImage, { presetColor } from '../../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../../view/NavWallpaperBackdrop';
import canvasAccountStore from '../../utils/canvas/CanvasAccountStore';
import canvasHistoryStore, {
  formatRunDiagnostics,
  formatRunSummary
} from '../../utils/canvas/CanvasHistoryStore';
import {
  BatchSignTarget,
  CanvasHistoryAccountItem,
  CanvasHistoryRun,
  CanvasSignInParams,
  CanvasSignOutcome,
  CanvasSignStatus,
  isRetryableCanvasStatus,
  isSignedCanvasStatus,
  statusLabelOf
} from '../../utils/canvas/CanvasModels';
import { validateCanvasQrUrl } from '../../utils/canvas/CanvasSessionCookie';
import { signBatchConcurrent } from '../../utils/canvas/CanvasSignInClient';

@Builder
export function CanvasBatchSignBuilder(_name: string, param?: CanvasSignInParams) {
  if (param) {
    CanvasBatchSignPage({ initialUrl: param.url, initialAccountIds: param.accountIds });
  } else {
    CanvasBatchSignPage();
  }
}

@Component
struct CanvasBatchSignPage {
  pathStack: NavPathStack = new NavPathStack();
  initialUrl: string = '';
  initialAccountIds: string[] = [];

  @State currentUrl: string = '';
  @State courseCode: string = '';
  @State courseName: string = '';
  @State outcomes: CanvasSignOutcome[] = [];
  @State running: boolean = false;
  @State previewHtmlAccountId: string = '';
  private previewWebController: webview.WebviewController = new webview.WebviewController();
  private lastSavedRun: CanvasHistoryRun | null = null;

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2200 });
    } catch (_e) {
      // ignore
    }
  }

  private async copyText(text: string, tip: string): Promise<void> {
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
      this.toast(tip);
    } catch (error) {
      const err = error as BusinessError;
      this.toast(`复制失败：${err.message ?? err.code}`);
    }
  }

  private signedCount(): number {
    let count = 0;
    for (let i = 0; i < this.outcomes.length; i++) {
      if (isSignedCanvasStatus(this.outcomes[i].status)) {
        count++;
      }
    }
    return count;
  }

  private failedCount(): number {
    let count = 0;
    for (let i = 0; i < this.outcomes.length; i++) {
      const s = this.outcomes[i].status;
      if (s !== CanvasSignStatus.PENDING && s !== CanvasSignStatus.SIGNING && !isSignedCanvasStatus(s)) {
        count++;
      }
    }
    return count;
  }

  private retryableAccountIds(): string[] {
    const ids: string[] = [];
    for (let i = 0; i < this.outcomes.length; i++) {
      if (isRetryableCanvasStatus(this.outcomes[i].status)) {
        ids.push(this.outcomes[i].accountId);
      }
    }
    return ids;
  }

  private statusColor(status: CanvasSignStatus): ResourceColor {
    if (isSignedCanvasStatus(status)) {
      return $r('app.color.green');
    }
    if (status === CanvasSignStatus.PENDING || status === CanvasSignStatus.SIGNING) {
      return presetColor[BackgroundImage.themeColor].accentColor;
    }
    return $r('app.color.red');
  }

  private async executeSign(qrUrl: string, accountIdsToRun: string[], isRetry: boolean): Promise<void> {
    const parsed = validateCanvasQrUrl(qrUrl);
    if (!parsed.valid) {
      this.toast(parsed.errorMessage);
      return;
    }
    this.currentUrl = parsed.normalizedUrl;
    this.courseCode = parsed.courseCode;

    const targets: BatchSignTarget[] = [];
    const nextOutcomes: CanvasSignOutcome[] = isRetry ? this.outcomes.slice() : [];

    for (let i = 0; i < accountIdsToRun.length; i++) {
      const acc = canvasAccountStore.findAccountById(accountIdsToRun[i]);
      if (acc === undefined) {
        continue;
      }
      targets.push({
        accountId: acc.id,
        displayName: acc.displayName,
        cookieValue: canvasAccountStore.getCookie(acc.id)
      });

      const placeholder: CanvasSignOutcome = {
        accountId: acc.id,
        displayName: acc.displayName,
        status: CanvasSignStatus.SIGNING,
        message: '正在直连 Canvas 签到...',
        courseName: '',
        httpStatus: 0,
        elapsedMs: 0,
        htmlBody: ''
      };

      if (isRetry) {
        let replaced = false;
        for (let j = 0; j < nextOutcomes.length; j++) {
          if (nextOutcomes[j].accountId === acc.id) {
            nextOutcomes[j] = placeholder;
            replaced = true;
            break;
          }
        }
        if (!replaced) {
          nextOutcomes.push(placeholder);
        }
      } else {
        nextOutcomes.push(placeholder);
      }
    }

    if (targets.length === 0) {
      this.toast('没有可执行签到的有效账号');
      return;
    }

    this.outcomes = nextOutcomes;
    this.running = true;

    await signBatchConcurrent(parsed.normalizedUrl, targets, (done: CanvasSignOutcome) => {
      if (done.courseName !== '' && this.courseName === '') {
        this.courseName = done.courseName;
      }
      const updated = this.outcomes.slice();
      for (let i = 0; i < updated.length; i++) {
        if (updated[i].accountId === done.accountId) {
          updated[i] = done;
          break;
        }
      }
      this.outcomes = updated;
    });

    this.running = false;
    this.lastSavedRun = canvasHistoryStore.appendFromOutcomes(this.courseCode, this.courseName, this.outcomes);
  }

  private async rescanForFailedAccounts(): Promise<void> {
    const retryIds = this.retryableAccountIds();
    if (retryIds.length === 0) {
      this.toast('没有需要补签的失败账号');
      return;
    }
    const options: scanBarcode.ScanOptions = {
      scanTypes: [scanCore.ScanType.QR_CODE, scanCore.ScanType.AZTEC_CODE, scanCore.ScanType.DATAMATRIX_CODE],
      enableMultiMode: false,
      enableAlbum: true
    };
    try {
      const result: scanBarcode.ScanResult = await scanBarcode.startScanForResult(hostContext(), options);
      const scanned = (result.originalValue ?? '').trim();
      if (scanned !== '') {
        await this.executeSign(scanned, retryIds, true);
      }
    } catch (error) {
      const err = error as BusinessError;
      if (err.code !== 1000500002) {
        this.toast(`补签扫码未完成：${err.message ?? err.code}`);
      }
    }
  }

  private currentRunSnapshot(): CanvasHistoryRun {
    if (this.lastSavedRun !== null) {
      return this.lastSavedRun;
    }
    return {
      id: 'current',
      time: Date.now(),
      course: this.courseCode,
      courseName: this.courseName,
      accounts: this.outcomes.map((o: CanvasSignOutcome): CanvasHistoryAccountItem => ({
        name: o.displayName,
        status: o.status,
        message: o.message,
        http: o.httpStatus,
        elapsed: o.elapsedMs
      }))
    };
  }

  build() {
    NavDestination() {
      Column() {
        // 汇总进度卡
        Column({ space: 8 }) {
          Row() {
            Text(this.courseName !== '' ? this.courseName : `课程码：${this.courseCode}`)
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.running ? '并发签到中...' : `成功 ${this.signedCount()} / ${this.outcomes.length}`)
              .fontSize(13)
              .fontColor(this.failedCount() === 0 && !this.running ? $r('app.color.green') : presetColor[BackgroundImage.themeColor].accentColor)
              .fontWeight(FontWeight.Medium)
          }
          .width('100%')

          if (this.currentUrl !== '') {
            Text(this.currentUrl)
              .fontSize(11)
              .fontColor($r('app.color.transparent_text'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
              .onClick(() => {
                this.copyText(this.currentUrl, '已复制签到链接');
              })
          }

          // 绿/红堆叠进度条
          Row() {
            if (this.outcomes.length > 0) {
              Row()
                .height(8)
                .layoutWeight(this.signedCount())
                .backgroundColor($r('app.color.green'))
              Row()
                .height(8)
                .layoutWeight(this.failedCount())
                .backgroundColor($r('app.color.red'))
              Row()
                .height(8)
                .layoutWeight(Math.max(0, this.outcomes.length - this.signedCount() - this.failedCount()))
                .backgroundColor($r('app.color.grid_border'))
            }
          }
          .width('100%')
          .height(8)
          .borderRadius(4)
          .clip(true)
          .backgroundColor($r('app.color.grid_border'))
        }
        .padding(14)
        .margin({ left: 12, right: 12, top: 8, bottom: 8 })
        .borderRadius(18)
        .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
        .backgroundColor(BackgroundImage.cardBgColor)
        .border({
          width: BackgroundImage.cardBorderWidth,
          color: BackgroundImage.cardBorderColor
        })

        // 逐账号结果列表
        List({ space: 8 }) {
          ForEach(this.outcomes, (item: CanvasSignOutcome) => {
            ListItem() {
              Column({ space: 6 }) {
                Row() {
                  Text(item.displayName)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .layoutWeight(1)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })

                  Text(statusLabelOf(item.status))
                    .fontSize(12)
                    .fontColor(Color.White)
                    .backgroundColor(this.statusColor(item.status))
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                    .borderRadius(10)
                }
                .width('100%')

                Row() {
                  Text(item.message)
                    .fontSize(13)
                    .fontColor($r('app.color.transparent_text'))
                    .layoutWeight(1)
                  if (item.httpStatus > 0 || item.elapsedMs > 0) {
                    Text(`HTTP ${item.httpStatus} · ${item.elapsedMs}ms`)
                      .fontSize(11)
                      .fontColor($r('app.color.transparent_text'))
                  }
                }
                .width('100%')

                if (item.htmlBody !== '') {
                  Row() {
                    Button(this.previewHtmlAccountId === item.accountId ? '收起原始页面' : '离线预览返回 HTML')
                      .buttonStyle(ButtonStyleMode.TEXTUAL)
                      .fontSize(12)
                      .fontColor(presetColor[BackgroundImage.themeColor].accentColor)
                      .onClick(() => {
                        this.previewHtmlAccountId = this.previewHtmlAccountId === item.accountId ? '' : item.accountId;
                      })
                  }
                  .width('100%')
                  .justifyContent(FlexAlign.End)
                }

                if (this.previewHtmlAccountId === item.accountId && item.htmlBody !== '') {
                  Web({ src: 'about:blank', controller: this.previewWebController })
                    .javaScriptAccess(false)
                    .blockNetwork(true)
                    .height(180)
                    .width('100%')
                    .borderRadius(10)
                    .onControllerAttached(() => {
                      try {
                        this.previewWebController.loadData(item.htmlBody, 'text/html', 'UTF-8');
                      } catch (_e) {
                        // ignore
                      }
                    })
                }
              }
              .padding(12)
              .width('100%')
              .borderRadius(16)
              .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
          .backgroundColor(BackgroundImage.cardBgColor)
          .border({
            width: BackgroundImage.cardBorderWidth,
            color: BackgroundImage.cardBorderColor
          })
            }
          }, (item: CanvasSignOutcome) => `${item.accountId}_${item.status}_${item.elapsedMs}_${this.previewHtmlAccountId === item.accountId}`)
        }
        .padding({ left: 12, right: 12, bottom: 10 })
        .layoutWeight(1)
        .width('100%')

        // 底部操作栏：失败补签 + 复制结果 + 复制诊断
        Row({ space: 8 }) {
          Button('复制结果')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .height(42)
            .layoutWeight(1)
            .onClick(() => {
              this.copyText(formatRunSummary(this.currentRunSnapshot()), '已复制签到结果汇总');
            })

          Button('复制诊断')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .height(42)
            .layoutWeight(1)
            .onClick(() => {
              this.copyText(formatRunDiagnostics(this.currentRunSnapshot()), '已复制签到诊断日志');
            })

          if (!this.running && this.retryableAccountIds().length > 0) {
            Button(`扫码补签(${this.retryableAccountIds().length})`)
              .height(42)
              .layoutWeight(1.4)
              .fontColor(Color.White)
              .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
              .onClick(() => {
                this.rescanForFailedAccounts();
              })
          }
        }
        .padding({ left: 12, right: 12, top: 8, bottom: 14 })
        .width('100%')
        .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
        .backgroundColor(BackgroundImage.cardBgColor)
      }
      .width('100%')
      .height('100%')
    }
    .title('批量签到执行', {
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .backButtonIcon($r('app.media.close'))
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      if (this.initialUrl !== '' && this.initialAccountIds.length > 0 && this.outcomes.length === 0) {
        this.executeSign(this.initialUrl, this.initialAccountIds, false);
      }
    })
  }
}
