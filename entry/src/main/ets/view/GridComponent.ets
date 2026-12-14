import { LinkSet, MultiLink } from '../constants/Links';
import { LINK } from '../constants/Links';
import * as FunctionOrder from '../utils/FunctionOrder';
import * as tools from '../utils/tools';
import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import CustomClickDialog from './CustomClickDialog';
import { Popup } from '@kit.ArkUI';
import MessageDialog from './MessageDialog';
import { resetWebName } from './MultiPageMenu';
import { linkPickerDialog, pushRedirect } from '../utils/PageRouter';

function workbenchAccent(): string {
  if (BackgroundImage.darkMode && BackgroundImage.themeColor === 0) {
    return '#5CA4FF';
  }
  return presetColor[BackgroundImage.themeColor].accentColor;
}

@Component
export struct GridComponent {
  @Prop gridData: LinkSet = { title: '', set: [] };
  @State gridIndex: number = 0;
  gridDialog: CustomDialogController | undefined;
  @Link copyMostUsedFunc: MultiLink[];

  pageInfo: NavPathStack = new NavPathStack();

  private isHeroShortcut(): boolean {
    return this.gridIndex === 0 && this.gridData.set.length <= 3;
  }

  build() {
    Column() {
      // 卡片头部：同济蓝竖向强调条 + 粗体标题 + 数量徽章
      Row({ space: 8 }) {
        Column()
          .width(3.5)
          .height(14)
          .borderRadius(2)
          .backgroundColor(workbenchAccent())

        Text(this.gridData.title)
          .fontSize('15fp')
          .fontColor($r('app.color.normal_text'))
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)

        Text(`${this.gridData.set.length} 项`)
          .fontSize('11fp')
          .fontColor(workbenchAccent())
          .fontWeight(FontWeight.Medium)
          .padding({ left: 8, right: 8, top: 2, bottom: 2 })
          .borderRadius(9)
          .backgroundColor(BackgroundImage.darkMode ? '#225CA4FF' : '#120B4EA2')
      }
      .padding({ left: '16vp', right: '14vp', top: '14vp', bottom: '6vp' })
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.isHeroShortcut()) {
        // 顶部 3 列核心快捷大卡（Canvas 签到 / 本地课表 / 待办与作业）
        Grid() {
          ForEach(this.gridData.set, (item: MultiLink, index: number) => {
            GridItem() {
              Column({ space: 6 }) {
                Stack() {
                  Image(FunctionOrder.gIndex_to_pic(this.gridIndex, index))
                    .objectFit(ImageFit.Contain)
                    .width('28vp')
                    .height('28vp')
                    .draggable(false)
                }
                .width('46vp')
                .height('46vp')
                .borderRadius(14)
                .backgroundColor(BackgroundImage.darkMode ? '#1F2F49' : '#FFFFFF')
                .shadow(ShadowStyle.OUTER_DEFAULT_XS)

                Text(item.title)
                  .fontSize('13fp')
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.normal_text'))
                  .textAlign(TextAlign.Center)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: 2 })

                if (item.url.length > 0 && item.url[0].subtitle !== undefined) {
                  Text(item.url[0].subtitle)
                    .fontSize('10.5fp')
                    .fontColor($r('app.color.transparent_text'))
                    .textAlign(TextAlign.Center)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
              }
              .width('100%')
              .height('100%')
              .padding({ left: 6, right: 6, top: 14, bottom: 12 })
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .borderRadius(16)
              .backgroundColor(BackgroundImage.darkMode ? '#162338' : '#F3F8FF')
              .border({
                width: 0.8,
                color: BackgroundImage.darkMode ? '#295CA4FF' : '#180B4EA2'
              })
              .stateStyles({
                normal: { .scale({ x: 1, y: 1 }) },
                pressed: { .scale({ x: 0.96, y: 0.96 }) }
              })
            }
            .focusable(false)
            .height('114vp')
            .gesture(LongPressGesture()
              .onAction((event: GestureEvent | undefined) => {
                if (!event) {
                  return;
                }
                this.openCustomClickDialog(this.gridIndex, index);
              })
            )
            .onClick(() => {
              const paramData = LINK[this.gridIndex]?.set[index];
              if (paramData) {
                this.openMultiLink(paramData, index);
                this.copyMostUsedFunc = FunctionOrder.mostUsedFunc;
              }
            })
          }, (item: MultiLink, index: number) => `hero_${index}_${JSON.stringify(item.title)}`)
        }
        .padding({ left: 12, right: 12, top: 6, bottom: 14 })
        .columnsGap('10vp')
        .scrollBar(BarState.Off)
        .columnsTemplate('1fr 1fr 1fr')
      } else {
        // 标准 4 列同济蓝圆角宫格
        Grid() {
          ForEach(this.gridData.set, (item: MultiLink, index: number) => {
            GridItem() {
              Column() {
                Stack() {
                  Image(FunctionOrder.gIndex_to_pic(this.gridIndex, index))
                    .objectFit(ImageFit.Contain)
                    .width('28vp')
                    .height('28vp')
                    .draggable(false)
                }
                .width('48vp')
                .height('48vp')
                .borderRadius(15)
                .backgroundColor(BackgroundImage.darkMode ? '#18263C' : '#F0F6FF')
                .border({
                  width: 0.8,
                  color: BackgroundImage.darkMode ? '#245CA4FF' : '#120B4EA2'
                })

                Text(item.title)
                  .fontSize('12fp')
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.normal_text'))
                  .textAlign(TextAlign.Center)
                  .lineHeight('15fp')
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: '7vp' })
                  .padding({ left: '2vp', right: '2vp' })
              }
              .width('100%')
              .padding({ top: '4vp', bottom: '4vp' })
              .justifyContent(FlexAlign.Start)
              .alignItems(HorizontalAlign.Center)
              .borderRadius(12)
              .stateStyles({
                normal: { .scale({ x: 1, y: 1 }) },
                pressed: { .scale({ x: 0.94, y: 0.94 }) }
              })
            }
            .focusable(false)
            .height('88vp')
            .gesture(LongPressGesture()
              .onAction((event: GestureEvent | undefined) => {
                if (!event) {
                  return;
                }
                this.openCustomClickDialog(this.gridIndex, index);
              })
            )
            .onClick(() => {
              const paramData = LINK[this.gridIndex]?.set[index];
              if (paramData) {
                this.openMultiLink(paramData, index);
                this.copyMostUsedFunc = FunctionOrder.mostUsedFunc;
              } else {
                this.getUIContext().getPromptAction().showToast({
                  message: $r('app.string.under_construction'),
                  duration: 500
                });
              }
            })
          }, (item: MultiLink, index: number) => `${this.gridIndex}_${index}_${JSON.stringify(item.title)}`)
        }
        .padding({ left: 10, right: 10, top: 6, bottom: 14 })
        .rowsGap('8vp')
        .columnsGap('4vp')
        .scrollBar(BarState.Off)
        .columnsTemplate('1fr 1fr 1fr 1fr')
      }
    }
    .margin({ bottom: '12vp' })
    .borderRadius(20)
    .backgroundBlurStyle(BackgroundImage.blurLevel)
    .backgroundColor(BackgroundImage.blurLevel === undefined ? $r('app.color.grid_background') : Color.Transparent)
    .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)
  }

  private openCustomClickDialog(gridIndex: number, index: number): void {
    this.gridDialog = new CustomDialogController({
      builder: CustomClickDialog({
        gridIndex: gridIndex,
        index: index,
        clickTimes: FunctionOrder.getClickCount(gridIndex, index),
        copyMostUsedFunc: this.copyMostUsedFunc
      }),
      autoCancel: false,
      gridCount: 4
    });
    this.gridDialog.open();
  }

  openMultiLink(linkDetail: MultiLink, linkIndex: number) {
    resetWebName(linkDetail.title);
    FunctionOrder.recordClick(this.gridIndex, linkIndex);
    FunctionOrder.refreshFunc();

    if (linkDetail.url.length === 1) {
      pushRedirect(this.pageInfo, linkDetail.url[0], linkDetail.title as string);
    } else if (linkDetail.url.length > 1) {
      this.gridDialog = new CustomDialogController({
        builder: linkPickerDialog({
          gridIndex: this.gridIndex,
          index: linkIndex,
          pageInfo: this.pageInfo
        }),
        autoCancel: true,
        gridCount: 3
      });
      this.gridDialog.open();
    }
  }
}

@Component
export struct MostRecentComponent {
  @Prop gridData: MultiLink[];
  gridDialog: CustomDialogController | undefined;
  @Link copyMostUsedFunc: MultiLink[];

  pageInfo: NavPathStack = new NavPathStack();
  @State showPopup: boolean = false;

  build() {
    Column() {
      // 最常访问标题栏（与下方分区卡片保持完全一致的同济蓝竖条语言）
      Row({ space: 6 }) {
        Column()
          .width(3.5)
          .height(14)
          .borderRadius(2)
          .backgroundColor(workbenchAccent())

        Text($r('app.string.ZuiChangFangWen'))
          .fontSize('15fp')
          .fontColor($r('app.color.normal_text'))
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)

        Button({ buttonStyle: ButtonStyleMode.NORMAL, type: ButtonType.Circle }) {
          Image($r('app.media.more'))
            .height(17)
            .width(17)
        }
        .height(32)
        .width(32)
        .onClick(() => {
          this.getUIContext().showTextPickerDialog({
            selected: FunctionOrder.maxRecord - 1,
            range: (tools.getContArray([[1, 28]], true) as string[]).map(count => `至多显示 ${count} 个`),
            defaultPickerItemHeight: 36,
            canLoop: false,
            onAccept: (value: TextPickerResult) => {
              FunctionOrder.setMaxRecord(value.index as number + 1);
              this.getUIContext().getPromptAction().showToast({ message: `已更改为 ${value.value}` });
              FunctionOrder.refreshFunc();
              this.copyMostUsedFunc = FunctionOrder.mostUsedFunc;
            }
          });
        })

        Button({ buttonStyle: ButtonStyleMode.NORMAL, type: ButtonType.Circle }) {
          Image($r('app.media.sort'))
            .height(17)
            .width(17)
        }
        .height(32)
        .width(32)
        .bindPopup(this.showPopup, {
          builder: this.frequencyPopup(),
          placement: Placement.Bottom,
          width: 300,
          onStateChange: (status) => {
            if (!status.isVisible) {
              this.showPopup = false;
            }
          }
        })
        .onClick(() => {
          this.showPopup = true;
        })

        Button({ buttonStyle: ButtonStyleMode.NORMAL, type: ButtonType.Circle }) {
          Image($r('app.media.eraser_line'))
            .height(17)
            .width(17)
        }
        .height(32)
        .width(32)
        .onClick(() => {
          this.gridDialog = new CustomDialogController({
            builder: MessageDialog({
              message: $r('app.string.delete_most_used_func_or_not'),
              onConfirm: () => {
                FunctionOrder.resetFunc();
                FunctionOrder.refreshFunc();
                this.copyMostUsedFunc = FunctionOrder.mostUsedFunc;
              }
            }),
            autoCancel: true,
            gridCount: 4
          });
          this.gridDialog.open();
        })
      }
      .padding({ top: '12vp', bottom: '6vp', left: '16vp', right: '12vp' })
      .clip(false)
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (FunctionOrder.order.length === 0) {
        Text('点击下方常用校园服务后，高频入口会自动固定在这里')
          .fontSize('12fp')
          .fontColor($r('app.color.transparent_text'))
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ left: 16, right: 16, top: 10, bottom: 16 })
      } else {
        Grid() {
          ForEach(this.gridData, (item: MultiLink, index: number) => {
            GridItem() {
              Column() {
                Stack() {
                  Image(FunctionOrder.gIndex_to_pic(-1, index))
                    .objectFit(ImageFit.Contain)
                    .width('28vp')
                    .height('28vp')
                    .draggable(false)
                }
                .width('48vp')
                .height('48vp')
                .borderRadius(15)
                .backgroundColor(BackgroundImage.darkMode ? '#18263C' : '#F0F6FF')
                .border({
                  width: 0.8,
                  color: BackgroundImage.darkMode ? '#245CA4FF' : '#120B4EA2'
                })

                Text(item.title)
                  .fontSize('12fp')
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.normal_text'))
                  .textAlign(TextAlign.Center)
                  .lineHeight('15fp')
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: '7vp' })
                  .padding({ left: '2vp', right: '2vp' })
              }
              .width('100%')
              .padding({ top: '4vp', bottom: '4vp' })
              .justifyContent(FlexAlign.Start)
              .alignItems(HorizontalAlign.Center)
              .borderRadius(12)
              .stateStyles({
                normal: { .scale({ x: 1, y: 1 }) },
                pressed: { .scale({ x: 0.94, y: 0.94 }) }
              })
            }
            .focusable(false)
            .height('88vp')
            .gesture(LongPressGesture()
              .onAction((event: GestureEvent | undefined) => {
                if (!event) {
                  return;
                }
                if (FunctionOrder.order.length <= index) {
                  this.getUIContext().getPromptAction().showToast({ message: $r('app.string.try_to_custom_empty') });
                } else {
                  const preName: string = FunctionOrder.order[index][0];
                  if (preName !== undefined) {
                    const preGridIndex = Number(preName.split('.')[0]);
                    const preIndex = Number(preName.split('.')[1]);
                    this.gridDialog = new CustomDialogController({
                      builder: CustomClickDialog({
                        gridIndex: preGridIndex,
                        index: preIndex,
                        clickTimes: FunctionOrder.getClickCount(preGridIndex, preIndex),
                        copyMostUsedFunc: this.copyMostUsedFunc
                      }),
                      autoCancel: false,
                      gridCount: 4
                    });
                    this.gridDialog.open();
                  }
                }
              })
            )
            .onClick(() => {
              if (FunctionOrder.order.length <= index) {
                this.getUIContext().getPromptAction().showToast({
                  message: $r('app.string.click_empty_gridData' + tools.getRandomInt(1, 5).toString()),
                  duration: 500
                });
              } else {
                const preName: string = FunctionOrder.order[index][0];
                if (preName) {
                  const preGridIndex = Number(preName.split('.')[0]);
                  const preIndex = Number(preName.split('.')[1]);
                  const target = LINK[preGridIndex]?.set[preIndex];
                  if (target) {
                    this.openMultiLink(target, preGridIndex, preIndex);
                    this.copyMostUsedFunc = FunctionOrder.mostUsedFunc;
                  }
                }
              }
            })
          }, (item: MultiLink, index: number) => `recent_${index}_${JSON.stringify(item.title)}`)
        }
        .padding({ left: 10, right: 10, top: 6, bottom: 14 })
        .rowsGap('8vp')
        .columnsGap('4vp')
        .scrollBar(BarState.Off)
        .columnsTemplate('1fr 1fr 1fr 1fr')
      }
    }
    .margin({ bottom: '12vp' })
    .borderRadius(20)
    .backgroundBlurStyle(BackgroundImage.blurLevel)
    .backgroundColor(BackgroundImage.blurLevel === undefined ? $r('app.color.grid_background') : Color.Transparent)
    .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)
  }

  @Builder frequencyPopup() {
    Row() {
      Popup({
        message: { text: $r('app.string.help0_content_brief') },
        showClose: false,
        buttons: [{
          text: $r('app.string.close_this_hint'),
          action: () => {
            this.showPopup = false;
          }
        }]
      })
    }
  }

  openMultiLink(linkDetail: MultiLink, gridIndex: number, linkIndex: number) {
    resetWebName(linkDetail.title);
    FunctionOrder.recordClick(gridIndex, linkIndex);
    FunctionOrder.refreshFunc();

    if (linkDetail.url.length === 1) {
      pushRedirect(this.pageInfo, linkDetail.url[0], linkDetail.title as string);
    } else if (linkDetail.url.length > 1) {
      this.gridDialog = new CustomDialogController({
        builder: linkPickerDialog({
          gridIndex: gridIndex,
          index: linkIndex,
          pageInfo: this.pageInfo
        }),
        autoCancel: true,
        gridCount: 3
      });
      this.gridDialog.open();
    }
  }
}
