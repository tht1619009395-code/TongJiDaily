import { LinkSet, MultiLink } from '../constants/Links';
import { LINK } from '../constants/Links';
import * as FunctionOrder from '../utils/FunctionOrder';
import BackgroundImage, { presetColor } from '../utils/BgImageManager';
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

  private subtitleOf(item: MultiLink): string {
    if (item.url.length > 0 && item.url[0].subtitle !== undefined) {
      return item.url[0].subtitle;
    }
    return '';
  }

  private openItemAt(index: number): void {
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
  }

  build() {
    if (this.gridIndex === 0) {
      // 1. 快捷工具：顶部同济蓝渐变 Bento Hero 卡片（自适应高度，背景图开启时呈半透明蓝玻璃质感）
      Column({ space: 12 }) {
        Row({ space: 8 }) {
          Column({ space: 2 }) {
            Text(this.gridData.title)
              .fontSize('16fp')
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
            Text('同济原生高频工具 · 一键直达')
              .fontSize('11.5fp')
              .fontColor('#D9FFFFFF')
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Text(`${this.gridData.set.length} 项`)
            .fontSize('11fp')
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
            .padding({ left: 10, right: 10, top: 3, bottom: 3 })
            .borderRadius(10)
            .backgroundColor('#2EFFFFFF')
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Grid() {
          ForEach(this.gridData.set, (item: MultiLink, index: number) => {
            GridItem() {
              Column({ space: 5 }) {
                Stack() {
                  Image(FunctionOrder.gIndex_to_pic(this.gridIndex, index))
                    .objectFit(ImageFit.Contain)
                    .width('26vp')
                    .height('26vp')
                    .draggable(false)
                }
                .width('44vp')
                .height('44vp')
                .borderRadius(14)
                .backgroundColor(BackgroundImage.showImage
                  ? (BackgroundImage.darkMode ? '#66223656' : '#B8EBF3FF')
                  : (BackgroundImage.darkMode ? '#223656' : '#EBF3FF'))

                Text(item.title)
                  .fontSize('13fp')
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.normal_text'))
                  .textAlign(TextAlign.Center)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: 2 })

                if (this.subtitleOf(item) !== '') {
                  Text(this.subtitleOf(item))
                    .fontSize('10.5fp')
                    .fontColor($r('app.color.transparent_text'))
                    .textAlign(TextAlign.Center)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
              }
              .width('100%')
              .constraintSize({ minHeight: 102 })
              .padding({ left: 6, right: 6, top: 12, bottom: 11 })
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .borderRadius(16)
              .backgroundColor(BackgroundImage.showImage
                ? (BackgroundImage.darkMode ? '#A8142033' : '#CCFFFFFF')
                : (BackgroundImage.darkMode ? '#142033' : '#FFFFFF'))
              .shadow(ShadowStyle.OUTER_DEFAULT_XS)
              .stateStyles({
                normal: { .scale({ x: 1, y: 1 }) },
                pressed: { .scale({ x: 0.96, y: 0.96 }) }
              })
            }
            .focusable(false)
            .onClick(() => this.openItemAt(index))
          }, (item: MultiLink, index: number) => `hero_${index}_${JSON.stringify(item.title)}`)
        }
        .rowsGap('10vp')
        .columnsGap('10vp')
        .scrollBar(BarState.Off)
        .columnsTemplate('1fr 1fr 1fr')
      }
      .padding({ left: 14, right: 14, top: 15, bottom: 15 })
      .margin({ bottom: '12vp' })
      .borderRadius(22)
      .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
      .linearGradient({
        angle: 135,
        colors: BackgroundImage.showImage
          ? (BackgroundImage.darkMode
            ? [['#B8164488', 0.0], ['#B80B2752', 1.0]]
            : [['#CC2078F0', 0.0], ['#CC0B4EA2', 1.0]])
          : (BackgroundImage.darkMode
            ? [['#164488', 0.0], ['#0B2752', 1.0]]
            : [['#2078F0', 0.0], ['#0B4EA2', 1.0]])
      })
      .border({
        width: BackgroundImage.cardBorderWidth,
        color: BackgroundImage.cardBorderColor
      })
      .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_SM)
    } else if (this.gridData.set.length === 4) {
      // 2×2 横排精致 Bento 双列卡片（自适应高度 + 液态毛玻璃）
      Column() {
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
        .padding({ left: '16vp', right: '14vp', top: '14vp', bottom: '8vp' })
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Grid() {
          ForEach(this.gridData.set, (item: MultiLink, index: number) => {
            GridItem() {
              Row({ space: 10 }) {
                Stack() {
                  Image(FunctionOrder.gIndex_to_pic(this.gridIndex, index))
                    .objectFit(ImageFit.Contain)
                    .width('24vp')
                    .height('24vp')
                    .draggable(false)
                }
                .width('42vp')
                .height('42vp')
                .borderRadius(13)
                .backgroundColor(BackgroundImage.showImage
                  ? (BackgroundImage.darkMode ? '#701F314D' : '#CCFFFFFF')
                  : (BackgroundImage.darkMode ? '#1F314D' : '#FFFFFF'))
                .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)

                Column({ space: 2 }) {
                  Text(item.title)
                    .fontSize('13.5fp')
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.normal_text'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  if (this.subtitleOf(item) !== '') {
                    Text(this.subtitleOf(item))
                      .fontSize('11fp')
                      .fontColor($r('app.color.transparent_text'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
              .constraintSize({ minHeight: 66 })
              .padding({ left: 11, right: 10, top: 10, bottom: 10 })
              .alignItems(VerticalAlign.Center)
              .borderRadius(16)
              .backgroundColor(BackgroundImage.innerCardBgColor)
              .border({
                width: 0.8,
                color: BackgroundImage.showImage
                  ? BackgroundImage.cardBorderColor
                  : (BackgroundImage.darkMode ? '#265CA4FF' : '#140B4EA2')
              })
              .stateStyles({
                normal: { .scale({ x: 1, y: 1 }) },
                pressed: { .scale({ x: 0.96, y: 0.96 }) }
              })
            }
            .focusable(false)
            .onClick(() => this.openItemAt(index))
          }, (item: MultiLink, index: number) => `bento2_${this.gridIndex}_${index}_${JSON.stringify(item.title)}`)
        }
        .padding({ left: 12, right: 12, top: 4, bottom: 14 })
        .rowsGap('10vp')
        .columnsGap('10vp')
        .scrollBar(BarState.Off)
        .columnsTemplate('1fr 1fr')
      }
      .margin({ bottom: '12vp' })
      .borderRadius(20)
      .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
      .backgroundColor(BackgroundImage.cardBgColor)
      .border({
        width: BackgroundImage.cardBorderWidth,
        color: BackgroundImage.cardBorderColor
      })
      .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)
    } else {
      // 3 列精致图文卡片矩阵（自适应高度 + 液态毛玻璃）
      Column() {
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
        .padding({ left: '16vp', right: '14vp', top: '14vp', bottom: '8vp' })
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Grid() {
          ForEach(this.gridData.set, (item: MultiLink, index: number) => {
            GridItem() {
              Column({ space: 5 }) {
                Stack() {
                  Image(FunctionOrder.gIndex_to_pic(this.gridIndex, index))
                    .objectFit(ImageFit.Contain)
                    .width('26vp')
                    .height('26vp')
                    .draggable(false)
                }
                .width('44vp')
                .height('44vp')
                .borderRadius(14)
                .backgroundColor(BackgroundImage.showImage
                  ? (BackgroundImage.darkMode ? '#701F314D' : '#CCFFFFFF')
                  : (BackgroundImage.darkMode ? '#1F314D' : '#FFFFFF'))
                .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)

                Text(item.title)
                  .fontSize('12.5fp')
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.normal_text'))
                  .textAlign(TextAlign.Center)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: 1 })

                if (this.subtitleOf(item) !== '') {
                  Text(this.subtitleOf(item))
                    .fontSize('10.5fp')
                    .fontColor($r('app.color.transparent_text'))
                    .textAlign(TextAlign.Center)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
              }
              .width('100%')
              .constraintSize({ minHeight: 98 })
              .padding({ left: 6, right: 6, top: 12, bottom: 10 })
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .borderRadius(16)
              .backgroundColor(BackgroundImage.innerCardBgColor)
              .border({
                width: 0.8,
                color: BackgroundImage.showImage
                  ? BackgroundImage.cardBorderColor
                  : (BackgroundImage.darkMode ? '#265CA4FF' : '#140B4EA2')
              })
              .stateStyles({
                normal: { .scale({ x: 1, y: 1 }) },
                pressed: { .scale({ x: 0.96, y: 0.96 }) }
              })
            }
            .focusable(false)
            .onClick(() => this.openItemAt(index))
          }, (item: MultiLink, index: number) => `bento3_${this.gridIndex}_${index}_${JSON.stringify(item.title)}`)
        }
        .padding({ left: 12, right: 12, top: 4, bottom: 14 })
        .rowsGap('10vp')
        .rowsGap('10vp')
        .columnsGap('10vp')
        .scrollBar(BarState.Off)
        .columnsTemplate('1fr 1fr 1fr')
      }
      .margin({ bottom: '12vp' })
      .borderRadius(20)
      .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
      .backgroundColor(BackgroundImage.cardBgColor)
      .border({
        width: BackgroundImage.cardBorderWidth,
        color: BackgroundImage.cardBorderColor
      })
      .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)
    }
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
