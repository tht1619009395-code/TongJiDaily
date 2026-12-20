import { CardExamRow } from './WidgetTypes';

const examStorage = new LocalStorage();

@Entry(examStorage)
@Component
struct ExamCard {
  @LocalStorageProp('title') title: string = '考试倒计时';
  @LocalStorageProp('count') count: number = 0;
  @LocalStorageProp('items') items: CardExamRow[] = [];
  @LocalStorageProp('lastRefresh') lastRefresh: string = '';

  build() {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        Text(this.title)
          .fontSize(13.5)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        if (this.count > 0) {
          Text(`${this.count} 场`)
            .fontSize(9.5)
            .fontColor($r('app.color.accent'))
            .backgroundColor($r('app.color.accent_soft'))
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(999)
        }
        Blank()
        Text(this.lastRefresh)
          .fontSize(9.5)
          .fontColor($r('app.color.text_secondary'))
        Image($r('app.media.refresh'))
          .width(14)
          .height(14)
          .opacity(0.75)
          .onClick(() => {
            postCardAction(this, { action: 'message', params: { action: 'refresh' } });
          })
      }
      .width('100%')

      if (this.items.length === 0) {
        Column({ space: 2 }) {
          Text('近期暂无考试')
            .fontSize(12.5)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('点击进入同济绳网管理考试安排')
            .fontSize(10)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Column({ space: 5 }) {
          ForEach(this.items.slice(0, 3), (item: CardExamRow, idx: number) => {
            Row({ space: 8 }) {
              Column({ space: 1 }) {
                Text(item.subject)
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(`${item.timeText} · ${item.location}`)
                  .fontSize(9.5)
                  .fontColor($r('app.color.text_secondary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Text(item.countdown)
                .fontSize(10)
                .fontWeight(FontWeight.Bold)
                .fontColor(item.urgent ? $r('app.color.danger') : $r('app.color.accent'))
                .backgroundColor(item.urgent ? $r('app.color.danger_soft') : $r('app.color.accent_soft'))
                .padding({ left: 6, right: 6, top: 3, bottom: 3 })
                .borderRadius(7)
            }
            .width('100%')
            .padding({ left: 8, right: 8, top: 5, bottom: 5 })
            .borderRadius(9)
            .backgroundColor($r('app.color.inner_bg'))
          }, (item: CardExamRow, idx: number) => `exw_${idx}_${item.subject}`)
        }
        .width('100%')
        .layoutWeight(1)
      }
    }
    .width('100%')
    .height('100%')
    .padding(12)
    .backgroundColor($r('app.color.card_bg'))
    .onClick(() => {
      postCardAction(this, {
        action: 'router',
        abilityName: 'EntryAbility',
        params: { router: 'Exams' }
      });
    })
  }
}
