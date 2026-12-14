
import { LengthUnit } from '@kit.ArkUI';
import { getContArray } from '../utils/tools';
import BackgroundImage from '../utils/BgImageManager';
import { common } from '@kit.AbilityKit';
import { WantAbility } from '../utils/WantAbility';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';

@Builder
export function HelpBuilder(name: string, param?: Object) {
  Help();
}

@Entry
@Component
struct Help {
  @State isContentShow: boolean[] = new Array(15).fill(false);
  context: UIContext = this.getUIContext();
  @State rotateAngle: number[] = new Array(15).fill(0);

  menuItems: Array<NavigationMenuItem> = [
    {
      value: $r('app.string.join_qq_group'),
      icon: $r('app.media.message_on_message'),
      action: () => {
        WantAbility.StartQQ(this.getUIContext().getHostContext() as common.UIAbilityContext);
      }
    }
  ];
  pathStack: NavPathStack = new NavPathStack();
  build() {
    NavDestination() {
      List() {
        ForEach(getContArray([[0, 11]]), (index: number) => {
          ListItem() {
            Column() {
              Row({ space: 12 }) {
                Text($r(`app.string.help${index}_title`))
                  .layoutWeight(1)
                  .fontSize(15)
                  .fontColor($r('app.color.normal_text'))
                  .fontWeight(FontWeight.Bold);
                Image($r('app.media.chevron_right'))
                  .height(20)
                  .width(20)
                  .rotate({ angle: this.rotateAngle[index] });
              }
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .onClick(() => {
                this.context.animateTo({
                  duration: 240,
                  curve: Curve.EaseOut
                }, () => {
                  this.isContentShow[index] = !this.isContentShow[index];
                  this.rotateAngle[index] = this.isContentShow[index] ? 90 : 0;
                });
              });

              if (this.isContentShow[index]) { // 判断当前按钮为“收起”显示内容区域
                Divider()
                  .color($r('app.color.grid_border'));

                Text($r(`app.string.help${index}_content`))
                  .backgroundColor(BackgroundImage.showImage ? BackgroundImage.subtleBgColor : $r('app.color.help_context'))
                  .fontColor($r('app.color.normal_text'))
                  .fontSize(14)
                  .borderRadius({ bottomLeft: 20, bottomRight: 20 })
                  .textAlign(TextAlign.Start)
                  .lineSpacing({ value: 5, unit: LengthUnit.FP })
                  .width('100%')
                  .padding({ top: 10, bottom: 12, left: 16, right: 16 })
              }
            }
            .backgroundColor(BackgroundImage.cardBgColor)
            .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
            .border({
              width: BackgroundImage.cardBorderWidth,
              color: BackgroundImage.cardBorderColor
            })
            .width('100%')
            .margin({ top: 10 })
            .borderRadius(20)
            .clip(true);
          };
        });
      }
      .contentEndOffset(40)
      .cachedCount(4)
      .padding({ left: 14, right: 14, top: 4, bottom: 12 })
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
      .height('100%')
      .width('100%');
    }
    .title($r('app.string.help'), {
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .menus(this.menuItems)
    .backButtonIcon($r('app.media.close'))
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}