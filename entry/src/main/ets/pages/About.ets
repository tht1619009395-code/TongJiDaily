import { common } from '@kit.AbilityKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { systemShare } from '@kit.ShareKit';
import { currentAppVersion } from '../constants/BasicConstants';
import { SimpleLink } from '../constants/Links';
import BackgroundImage from '../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import { WantAbility } from '../utils/WantAbility';
import UpdateInfo from '../view/UpdateInfo';

@Builder
export function AboutBuilder(_name: string, _param?: Object) {
  About();
}

@Entry
@Component
struct About {
  private context = this.getUIContext();
  @State showUpdateLog: boolean = false;
  private shareController: systemShare.ShareController | undefined = undefined;
  private iconThumbnail: Uint8Array | undefined = undefined;
  pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        Scroll() {
          Column() {
            Column({ space: 8 }) {
              Image($r('app.media.icon_round'))
                .width(84)
                .height(84)
                .borderRadius(20)
                .margin({ top: 24, bottom: 8 })
                .draggable(false)

              Text($r('app.string.welcome_to_app'))
                .fontSize(22)
                .fontColor($r('app.color.normal_text'))
                .fontWeight(FontWeight.Bold)

              Text() {
                Span($r('app.string.version', currentAppVersion))
                  .onClick(() => {
                    this.showUpdateLog = true;
                  })
                Span('  |  ')
                  .decoration(undefined)
                  .fontColor(undefined)
                Span($r('app.string.homepage_website'))
                  .onClick(() => {
                    this.pathStack.pushPath({
                      name: 'Webview',
                      param: {
                        title: $r('app.string.homepage_website'),
                        url: 'https://github.com/Your-USTC/DailyNic_HMOS'
                      } as SimpleLink
                    });
                  })
              }
              .margin({ top: 6, bottom: 8 })
              .fontColor($r('app.color.active_text'))
              .decoration({
                type: TextDecorationType.Underline,
                color: $r('app.color.active_text')
              })
              .bindSheet($$this.showUpdateLog, this.UpdateLog(), {
                detents: [SheetSize.LARGE],
                preferType: SheetType.CENTER,
                title: { subtitle: $r('app.string.version', currentAppVersion), title: $r('app.string.update_log') },
                backgroundColor: Color.Transparent,
                blurStyle: BlurStyle.Regular
              })

              Text() {
                Span($r('app.string.github'))
                  .fontColor($r('app.color.active_text'))
                  .decoration({
                    type: TextDecorationType.Underline,
                    color: $r('app.color.active_text')
                  })
                  .onClick(() => {
                    this.context.showAlertDialog({
                      title: $r('app.string.about_to_open_github'),
                      message: $r('app.string.about_to_open_github_failed'),
                      confirm: {
                        value: $r('app.string.ok'),
                        action: () => {
                          WantAbility.openGitHub(this.getUIContext().getHostContext() as common.UIAbilityContext);
                        }
                      }
                    });
                  })

                ImageSpan($r('app.media.GPLv3'))
                  .height(20)
                  .margin({ left: 10 })
                  .objectFit(ImageFit.Fill)
                  .verticalAlign(ImageSpanAlignment.BOTTOM)
                  .onClick(() => {
                    this.pathStack.pushPath({
                      name: 'Webview',
                      param: {
                        title: $r('app.string.open_source_license'),
                        url: $rawfile('OpenSourceLicense.html')
                      } as SimpleLink
                    });
                  })
              }

              Row({ space: 15 }) {
                Text($r('app.string.main_developer_list'))
                  .textAlign(TextAlign.Center)
                Text($r('app.string.special_thanks'))
                  .textAlign(TextAlign.Center)
              }
              .margin({ top: 15 })

              Text($r('app.string.legacy_developer_list'))
                .textAlign(TextAlign.Center)
                .margin({ top: 12 })

              Text($r('app.string.credits'))
                .textAlign(TextAlign.Center)
                .margin({ top: 12, bottom: 12 })

              Text() {
                Span($r('app.string.terms_of_use_and_privacy_policy'))
                  .onClick(() => {
                    this.pathStack.pushPath({
                      name: 'Webview',
                      param: {
                        title: $r('app.string.terms_of_use_and_privacy_policy'),
                        url: $rawfile('TermsOfUse.html')
                      } as SimpleLink
                    });
                  })

                Span('  |  ')
                  .decoration(undefined)
                  .fontColor(undefined)

                Span($r('app.string.beian_info'))
                  .decoration(undefined)
                  .fontColor($r('app.color.normal_text'))
              }
              .fontSize(12)
              .fontColor($r('app.color.active_text'))
              .decoration({
                type: TextDecorationType.Underline,
                color: $r('app.color.active_text')
              })
            }
            .margin({ top: 20, left: 14, right: 14 })
            .padding(16)
            .width('92%')
            .borderRadius(16)
            .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
            .backgroundColor(BackgroundImage.cardBgColor)
            .border({
              width: BackgroundImage.cardBorderWidth,
              color: BackgroundImage.cardBorderColor
            })
          }
          .width('100%')
          .justifyContent(FlexAlign.Start)
        }
        .align(Alignment.Top)
        .width('100%')
        .height('100%')
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: false })
        .padding({ bottom: 20 })
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Row() {
          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.close'))
              .height(24)
              .width(24)
              .draggable(false)
          }
          .height(42)
          .width(42)
          .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
          .backgroundColor(BackgroundImage.cardBgColor)
          .onClick(() => {
            this.pathStack.pop();
          });

          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.share'))
              .height(24)
              .width(24)
              .draggable(false)
          }
          .height(42)
          .width(42)
          .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
          .backgroundColor(BackgroundImage.cardBgColor)
          .onClick(() => {
            if (this.iconThumbnail === undefined) {
              this.iconThumbnail = ((this.context.getHostContext() as common.UIAbilityContext).resourceManager)
                .getRawFileContentSync('IconThumbnail.png');
            }
            if (this.shareController === undefined) {
              const shareData = new systemShare.SharedData({
                utd: uniformTypeDescriptor.UniformDataType.TEXT,
                content: '推荐面向同济大学师生的「济事通」HarmonyOS 客户端！支持同济工作台、12 节次课表、Canvas 课堂批量签到与华为云凭据同步，开源免费无广告。',
                title: '济事通 for HarmonyOS NEXT',
                thumbnail: this.iconThumbnail,
                description: '同济大学非官方开源 HarmonyOS 客户端。'
              });
              this.shareController = new systemShare.ShareController(shareData);
            }
            this.shareController.show(this.context.getHostContext() as common.UIAbilityContext, {
              selectionMode: systemShare.SelectionMode.SINGLE,
              previewMode: systemShare.SharePreviewMode.DETAIL
            }).catch((error: BusinessError) => {
              console.error(`ShareController show error: ${error.code}, ${error.message}`);
            });
          });
        }
        .justifyContent(FlexAlign.SpaceBetween)
        .width('100%')
        .padding({ top: 8, left: 12, right: 12 })
      }
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
    .hideTitleBar(true)
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }

  @Builder
  UpdateLog() {
    UpdateInfo()
      .padding({ bottom: 12 })
  }
}
