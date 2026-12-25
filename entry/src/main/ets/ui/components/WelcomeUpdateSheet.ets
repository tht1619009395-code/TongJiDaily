import { APP_VERSION_TAG } from '../../core/models/AppModels';
import { RELEASE_LOGS, ReleaseHighlight, ReleaseLogEntry } from '../../core/models/ReleaseNotes';
import AppState from '../../core/store/AppState';

/**
 * 每次版本更新后自动弹出的欢迎与功能更新说明（支持在「关于 → 更新日志」随时再次查看）。
 */
@ComponentV2
export struct WelcomeUpdateSheet {
  @Event onDismiss: () => void = () => {};
  @Local showHistory: boolean = false;

  private currentRelease(): ReleaseLogEntry {
    return RELEASE_LOGS[0];
  }

  private historyReleases(): ReleaseLogEntry[] {
    return RELEASE_LOGS.slice(1);
  }

  build() {
    Column({ space: 14 }) {
      // 顶部关闭按钮栏 + 品牌欢迎语
      Stack({ alignContent: Alignment.TopEnd }) {
        Column({ space: 8 }) {
          Stack({ alignContent: Alignment.Center }) {
            Circle()
              .width(84)
              .height(84)
              .fill(AppState.isDark ? '#2B4DA3FF' : '#240B4EA2')
              .blur(12)
            Image($r('app.media.startIcon'))
              .width(68)
              .height(68)
              .borderRadius(19)
              .border({ width: 1.2, color: AppState.isDark ? '#59B8DAFF' : '#CCFFFFFF' })
              .shadow({ radius: 18, color: AppState.isDark ? '#4D000000' : '#260B4EA2', offsetY: 6 })
          }

          Text(`欢迎来到「同济绳网」${APP_VERSION_TAG}`)
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .textAlign(TextAlign.Center)

          Text(this.currentRelease().headline)
            .fontSize(12.5)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.accent'))
            .backgroundColor($r('app.color.accent_soft'))
            .padding({ left: 12, right: 12, top: 4, bottom: 4 })
            .borderRadius(999)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding({ top: 6 })

        Row() {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(15)
            .fontColor([$r('app.color.text_secondary')])
        }
        .width(32)
        .height(32)
        .borderRadius(16)
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.inner_bg'))
        .border({ width: 0.6, color: $r('app.color.card_border') })
        .onClick(() => {
          this.onDismiss();
        })
      }
      .width('100%')

      // 更新亮点滚动列表
      Scroll() {
        Column({ space: 10 }) {
          ForEach(this.currentRelease().highlights, (item: ReleaseHighlight, idx: number) => {
            Row({ space: 10 }) {
              Text(item.badge)
                .fontSize(10.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .backgroundColor($r('app.color.accent'))
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .borderRadius(9)
                .flexShrink(0)

              Column({ space: 3 }) {
                Text(item.title)
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .width('100%')
                Text(item.detail)
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .lineHeight(18)
                  .width('100%')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
            .padding(12)
            .borderRadius(15)
            .backgroundColor(AppState.isDark ? '#281C2C46' : '#A6FFFFFF')
            .border({ width: 0.7, color: AppState.isDark ? '#2EB8D8FF' : '#CCFFFFFF' })
          }, (item: ReleaseHighlight, idx: number) => `cur_${idx}_${item.title}`)

          // 折叠的历史版本说明
          if (this.historyReleases().length > 0) {
            Button(this.showHistory ? '收起历史版本日志' : `查看历史版本记录 (${this.historyReleases().length})`)
              .width('100%')
              .height(34)
              .fontSize(12)
              .fontColor($r('app.color.accent'))
              .backgroundColor($r('app.color.accent_soft'))
              .borderRadius(12)
              .onClick(() => { this.showHistory = !this.showHistory; })

            if (this.showHistory) {
              ForEach(this.historyReleases(), (log: ReleaseLogEntry) => {
                Column({ space: 6 }) {
                  Row() {
                    Text(log.versionTag)
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.accent'))
                    Text(` · ${log.headline}`)
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                      .layoutWeight(1)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(log.dateLabel)
                      .fontSize(10.5)
                      .fontColor($r('app.color.text_secondary'))
                  }
                  .width('100%')

                  ForEach(log.highlights, (h: ReleaseHighlight, idx: number) => {
                    Text(`• ${h.title}：${h.detail}`)
                      .fontSize(11.5)
                      .fontColor($r('app.color.text_secondary'))
                      .lineHeight(17)
                      .width('100%')
                  }, (h: ReleaseHighlight, idx: number) => `his_${log.versionTag}_${idx}`)
                }
                .width('100%')
                .padding(12)
                .borderRadius(14)
                .backgroundColor(AppState.isDark ? '#1F18263D' : '#80FFFFFF')
                .border({ width: 0.6, color: $r('app.color.card_border') })
              }, (log: ReleaseLogEntry) => `log_${log.versionTag}`)
            }
          }
        }
        .width('100%')
        .padding({ bottom: 8 })
      }
      .constraintSize({ maxHeight: 340 })
      .scrollBar(BarState.Off)

      Button('开启全新体验')
        .width('100%')
        .height(48)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
        .borderRadius(16)
        .shadow({ radius: 16, color: AppState.isDark ? '#4D2563EB' : '#3D0B4EA2', offsetY: 6 })
        .onClick(() => {
          this.onDismiss();
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 10, bottom: 24 })
  }
}
