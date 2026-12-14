import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import BackgroundImage from '../../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../../view/NavWallpaperBackdrop';
import canvasHistoryStore, {
  formatRunDiagnostics,
  formatRunSummary,
  formatTimestamp
} from '../../utils/canvas/CanvasHistoryStore';
import {
  CanvasHistoryAccountItem,
  CanvasHistoryRun,
  isSignedCanvasStatus,
  statusLabelOf
} from '../../utils/canvas/CanvasModels';

@Builder
export function CanvasHistoryBuilder(_name: string, _param?: Object) {
  CanvasHistoryPage();
}

@Component
struct CanvasHistoryPage {
  pathStack: NavPathStack = new NavPathStack();
  @State runs: CanvasHistoryRun[] = [];
  @State selectedRun: CanvasHistoryRun | null = null;
  @State showDetailSheet: boolean = false;

  private refresh(): void {
    this.runs = canvasHistoryStore.listRuns();
  }

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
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

  private signedCountOf(run: CanvasHistoryRun): number {
    let n = 0;
    for (let i = 0; i < run.accounts.length; i++) {
      if (isSignedCanvasStatus(run.accounts[i].status)) {
        n++;
      }
    }
    return n;
  }

  @Builder
  RunDetailSheetBuilder() {
    Column({ space: 10 }) {
      if (this.selectedRun !== null) {
        Text(this.selectedRun.courseName !== ''
          ? `${this.selectedRun.courseName} (${this.selectedRun.course})`
          : `课程码：${this.selectedRun.course}`)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .width('100%')

        Text(`时间：${formatTimestamp(this.selectedRun.time)} · 成功 ${this.signedCountOf(this.selectedRun)}/${this.selectedRun.accounts.length}`)
          .fontSize(13)
          .fontColor($r('app.color.transparent_text'))
          .width('100%')

        List({ space: 8 }) {
          ForEach(this.selectedRun.accounts, (acc: CanvasHistoryAccountItem, index: number) => {
            ListItem() {
              Column({ space: 4 }) {
                Row() {
                  Text(acc.name)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .layoutWeight(1)
                  Text(statusLabelOf(acc.status))
                    .fontSize(12)
                    .fontColor(Color.White)
                    .backgroundColor(isSignedCanvasStatus(acc.status) ? $r('app.color.green') : $r('app.color.red'))
                    .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                    .borderRadius(8)
                }
                .width('100%')

                Row() {
                  Text(acc.message)
                    .fontSize(12)
                    .fontColor($r('app.color.transparent_text'))
                    .layoutWeight(1)
                  Text(`HTTP ${acc.http} · ${acc.elapsed}ms`)
                    .fontSize(11)
                    .fontColor($r('app.color.transparent_text'))
                }
                .width('100%')
              }
              .padding(10)
              .width('100%')
              .borderRadius(12)
              .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
              .backgroundColor(BackgroundImage.cardBgColor)
              .border({
                width: BackgroundImage.cardBorderWidth,
                color: BackgroundImage.cardBorderColor
              })
            }
          }, (acc: CanvasHistoryAccountItem, index: number) => `${index}_${acc.name}_${acc.status}`)
        }
        .layoutWeight(1)
        .width('100%')

        Row({ space: 8 }) {
          Button('复制汇总')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .layoutWeight(1)
            .onClick(() => {
              if (this.selectedRun !== null) {
                this.copyText(formatRunSummary(this.selectedRun), '已复制签到汇总');
              }
            })
          Button('复制诊断')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .layoutWeight(1)
            .onClick(() => {
              if (this.selectedRun !== null) {
                this.copyText(formatRunDiagnostics(this.selectedRun), '已复制诊断日志');
              }
            })
          Button('删除此条')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .fontColor($r('app.color.red'))
            .layoutWeight(1)
            .onClick(() => {
              if (this.selectedRun !== null) {
                canvasHistoryStore.deleteRun(this.selectedRun.id);
                this.showDetailSheet = false;
                this.refresh();
                this.toast('已删除记录');
              }
            })
        }
        .width('100%')
      }
    }
    .padding(16)
    .height('100%')
    .width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        if (this.runs.length === 0) {
          Column({ space: 8 }) {
            Text('暂无 Canvas 签到记录')
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
            Text('完成课堂批量签到后，系统会自动保留最近 50 次签到明细。')
              .fontSize(13)
              .fontColor($r('app.color.transparent_text'))
          }
          .justifyContent(FlexAlign.Center)
          .width('100%')
          .height('100%')
        } else {
          List({ space: 10 }) {
            ForEach(this.runs, (run: CanvasHistoryRun) => {
              ListItem() {
                Column({ space: 6 }) {
                  Row() {
                    Text(run.courseName !== '' ? run.courseName : `课程码 ${run.course}`)
                      .fontSize(16)
                      .fontWeight(FontWeight.Bold)
                      .layoutWeight(1)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(`${this.signedCountOf(run)} / ${run.accounts.length} 成功`)
                      .fontSize(13)
                      .fontColor(this.signedCountOf(run) === run.accounts.length ? $r('app.color.green') : $r('app.color.red'))
                      .fontWeight(FontWeight.Medium)
                  }
                  .width('100%')

                  Text(formatTimestamp(run.time))
                    .fontSize(12)
                    .fontColor($r('app.color.transparent_text'))
                    .width('100%')

                  Row() {
                    if (run.accounts.length > 0) {
                      Row()
                        .height(6)
                        .layoutWeight(this.signedCountOf(run))
                        .backgroundColor($r('app.color.green'))
                      Row()
                        .height(6)
                        .layoutWeight(run.accounts.length - this.signedCountOf(run))
                        .backgroundColor($r('app.color.red'))
                    }
                  }
                  .width('100%')
                  .height(6)
                  .borderRadius(3)
                  .clip(true)
                  .backgroundColor($r('app.color.grid_border'))
                }
                .padding(14)
                .width('100%')
                .borderRadius(16)
                .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
                .backgroundColor(BackgroundImage.cardBgColor)
                .border({
                  width: BackgroundImage.cardBorderWidth,
                  color: BackgroundImage.cardBorderColor
                })
                .onClick(() => {
                  this.selectedRun = run;
                  this.showDetailSheet = true;
                })
              }
            }, (run: CanvasHistoryRun) => run.id)
          }
          .padding({ left: 12, right: 12, top: 8, bottom: 16 })
          .width('100%')
          .height('100%')
        }
      }
      .width('100%')
      .height('100%')
      .bindSheet($$this.showDetailSheet, this.RunDetailSheetBuilder(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.CENTER,
        title: { title: '签到明细' }
      })
    }
    .title('签到历史（最近 50 条）', {
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .menus([
      {
        value: '清空历史',
        icon: $r('app.media.trash_red'),
        action: (): void => {
          if (this.runs.length === 0) {
            return;
          }
          this.getUIContext().showAlertDialog({
            title: '清空签到历史',
            message: '确定清空本地保存的全部签到记录吗？',
            autoCancel: true,
            primaryButton: { value: '取消', action: () => {} },
            secondaryButton: {
              value: '清空',
              fontColor: $r('app.color.red'),
              action: () => {
                canvasHistoryStore.clearAll();
                this.refresh();
                this.toast('已清空全部签到历史');
              }
            }
          });
        }
      }
    ])
    .backButtonIcon($r('app.media.close'))
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.refresh();
    })
    .onShown(() => {
      this.refresh();
    })
  }
}
