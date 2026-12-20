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
import { SectionTitleBar } from '../components/CommonWidgets';

@Builder
export function AboutPageBuilder() {
  AboutPage()
}

@ComponentV2
export struct AboutPage {
  private pathStack: NavPathStack = new NavPathStack();

  private async copyText(text: string, label: string): Promise<void> {
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
      this.getUIContext().getPromptAction().showToast({ message: `已复制${label}：${text}` });
    } catch (_e) {
      // ignore
    }
  }

  @Builder
  infoRow(label: string, value: string, onTap?: () => void) {
    Row() {
      Text(label)
        .fontSize(14.5)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      Text(value)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .margin({ right: onTap ? 6 : 0 })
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

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 14 }) {
          // 品牌卡
          Column({ space: 8 }) {
            Image($r('app.media.startIcon'))
              .width(76)
              .height(76)
              .borderRadius(20)
              .border({ width: 1, color: $r('app.color.card_border') })
            Text('同济绳网')
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text(`TJ Inter-Knot · ${APP_VERSION_TAG}`)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent'))
              .backgroundColor($r('app.color.accent_soft'))
              .padding({ left: 12, right: 12, top: 4, bottom: 4 })
              .borderRadius(999)
            Text('同济大学专属全栈自研原生校园助手\n100% 自研 ArkUI V2 · 零第三方代码依赖 · MIT 协议开源')
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .textAlign(TextAlign.Center)
              .lineHeight(18)
              .margin({ top: 4 })
          }
          .width('100%')
          .padding(22)
          .borderRadius(22)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 0.7, color: $r('app.color.card_border') })
          .alignItems(HorizontalAlign.Center)

          // 项目与作者信息
          Column() {
            SectionTitleBar({ title: '项目与作者', badge: 'MIT License' })
            this.infoRow('包名', APP_BUNDLE_NAME)
            Divider().color($r('app.color.card_border'))
            this.infoRow('版本号', `${APP_VERSION_NAME} (${APP_VERSION_TAG})`)
            Divider().color($r('app.color.card_border'))
            this.infoRow('开源协议', 'MIT License (100% 自研)')
            Divider().color($r('app.color.card_border'))
            this.infoRow('开发者', `@${AUTHOR_GITHUB_USER}`, () => {
              const p: WebPageParam = { title: 'GitHub 开源仓库', url: PROJECT_REPO_URL };
              this.pathStack.pushPath({ name: 'CampusWeb', param: p });
            })
            Divider().color($r('app.color.card_border'))
            this.infoRow('联系 QQ（点击复制）', CONTACT_QQ, () => {
              this.copyText(CONTACT_QQ, 'QQ 号');
            })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 14, bottom: 6 })
          .borderRadius(20)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 0.7, color: $r('app.color.card_border') })

          // 法律与声明（本地离线 rawfile）
          Column() {
            this.infoRow('用户协议与隐私说明', '离线查看', () => {
              const p: WebPageParam = { title: '用户协议与隐私说明', url: '', rawfile: 'TermsOfUse.html' };
              this.pathStack.pushPath({ name: 'CampusWeb', param: p });
            })
            Divider().color($r('app.color.card_border'))
            this.infoRow('MIT 开源许可与架构声明', '离线查看', () => {
              const p: WebPageParam = { title: 'MIT 开源许可与声明', url: '', rawfile: 'OpenSourceLicense.html' };
              this.pathStack.pushPath({ name: 'CampusWeb', param: p });
            })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 6, bottom: 6 })
          .borderRadius(20)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 0.7, color: $r('app.color.card_border') })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 28 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
      .scrollBar(BarState.Off)
    }
    .title('关于同济绳网')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
