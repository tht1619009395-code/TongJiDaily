import { pasteboard } from '@kit.BasicServicesKit';
import {
  APP_BUNDLE_NAME,
  APP_VERSION_NAME,
  APP_VERSION_TAG,
  AUTHOR_GITHUB_USER,
  CONTACT_QQ,
  PROJECT_REPO_URL,
  WebPageParam
} from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { ImmersiveTopBar, SectionTitleBar } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';
import { WelcomeUpdateSheet } from '../components/WelcomeUpdateSheet';

@Builder
export function AboutPageBuilder() {
  AboutPage()
}

@ComponentV2
export struct AboutPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local showChangelogSheet: boolean = false;

  private async copyText(text: string, label: string): Promise<void> {
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
      this.getUIContext().getPromptAction().showToast({ message: `已复制${label}：${text}` });
    } catch (_e) { /* ignore */ }
  }

  @Builder
  infoRow(symbol: Resource, label: string, value: string, onTap?: () => void) {
    Row({ space: 10 }) {
      SymbolGlyph(symbol)
        .fontSize(16)
        .fontColor([$r('app.color.accent')])
      Text(label)
        .fontSize(14.5)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      Text(value)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .margin({ right: onTap ? 4 : 0 })
      if (onTap) {
        Image($r('app.media.chevron_right')).width(14).height(14).opacity(0.6)
      }
    }
    .width('100%')
    .constraintSize({ minHeight: 46 })
    .onClick(() => {
      if (onTap) {
        onTap();
      }
    })
  }

  @Builder
  changelogSheetBuilder() {
    WelcomeUpdateSheet({
      onDismiss: () => {
        this.showChangelogSheet = false;
      }
    })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        AtmosphereBackdrop()

        Column() {
          ImmersiveTopBar({
            title: '关于同济绳网',
            onBack: () => { this.pathStack.pop(); }
          })

          Scroll() {
          Column({ space: 14 }) {
            // 品牌液态玻璃卡
            LiquidGlassCard({ cardRadius: 24, cardPadding: 22 }) {
              Column({ space: 8 }) {
                Stack({ alignContent: Alignment.Center }) {
                  Circle()
                    .width(92)
                    .height(92)
                    .fill(AppState.isDark ? '#334DA3FF' : '#240B4EA2')
                    .blur(12)
                  Image($r('app.media.startIcon'))
                    .width(76)
                    .height(76)
                    .borderRadius(20)
                    .border({ width: 1.2, color: AppState.isDark ? '#59B8DAFF' : '#EEFFFFFF' })
                }
                Text('同济绳网')
                  .fontSize(22)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                Text(`TJ Inter-Knot · ${APP_VERSION_TAG} · API 26+`)
                  .fontSize(12.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.accent'))
                  .backgroundColor($r('app.color.accent_soft'))
                  .padding({ left: 12, right: 12, top: 4, bottom: 4 })
                  .borderRadius(999)
                Text('同济大学专属全栈自研原生校园助手\n100% 自研 ArkUI V2 · 液态玻璃光学材质 · MIT 协议开源')
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .textAlign(TextAlign.Center)
                  .lineHeight(18)
                  .margin({ top: 4 })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }

            // 项目与作者信息
            LiquidGlassCard({ cardRadius: 22, cardPadding: { left: 16, right: 16, top: 14, bottom: 6 } }) {
              Column() {
                SectionTitleBar({ title: '项目与作者', badge: 'MIT License', symbol: $r('sys.symbol.info_circle') })
                this.infoRow($r('sys.symbol.folder'), '应用包名', APP_BUNDLE_NAME)
                Divider().color($r('app.color.card_border')).opacity(0.6)
                this.infoRow($r('sys.symbol.star'), '当前版本', `${APP_VERSION_NAME} (${APP_VERSION_TAG})`)
                Divider().color($r('app.color.card_border')).opacity(0.6)
                this.infoRow($r('sys.symbol.lock'), '开源协议', 'MIT License (100% 自研)')
                Divider().color($r('app.color.card_border')).opacity(0.6)
                this.infoRow($r('sys.symbol.person'), '开发者仓库', `@${AUTHOR_GITHUB_USER}`, () => {
                  const p: WebPageParam = { title: 'GitHub 开源仓库', url: PROJECT_REPO_URL };
                  this.pathStack.pushPath({ name: 'CampusWeb', param: p });
                })
                Divider().color($r('app.color.card_border')).opacity(0.6)
                this.infoRow($r('sys.symbol.link'), '交流 QQ（点按复制）', CONTACT_QQ, () => {
                  this.copyText(CONTACT_QQ, 'QQ 号');
                })
              }
              .width('100%')
            }

            // 法律与更新日志
            LiquidGlassCard({ cardRadius: 22, cardPadding: { left: 16, right: 16, top: 6, bottom: 6 } }) {
              Column() {
                this.infoRow($r('sys.symbol.bell'), '欢迎页与更新日志', APP_VERSION_TAG, () => {
                  this.showChangelogSheet = true;
                })
                Divider().color($r('app.color.card_border')).opacity(0.6)
                this.infoRow($r('sys.symbol.doc'), '用户协议与隐私说明', '离线查看', () => {
                  const p: WebPageParam = { title: '用户协议与隐私说明', url: '', rawfile: 'TermsOfUse.html' };
                  this.pathStack.pushPath({ name: 'CampusWeb', param: p });
                })
                Divider().color($r('app.color.card_border')).opacity(0.6)
                this.infoRow($r('sys.symbol.book'), 'MIT 开源许可与架构声明', '离线查看', () => {
                  const p: WebPageParam = { title: 'MIT 开源许可与声明', url: '', rawfile: 'OpenSourceLicense.html' };
                  this.pathStack.pushPath({ name: 'CampusWeb', param: p });
                })
              }
              .width('100%')
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: AppState.bottomInsetVp + 28 })
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(Color.Transparent)
    .bindSheet($$this.showChangelogSheet, this.changelogSheetBuilder(), {
      height: SheetSize.FIT_CONTENT,
      dragBar: true,
      showClose: false,
      blurStyle: BlurStyle.COMPONENT_ULTRA_THICK,
      backgroundColor: AppState.isDark ? '#E6141C2B' : '#E0F5F9FF'
    })
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
