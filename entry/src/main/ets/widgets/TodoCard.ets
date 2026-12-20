import { CardTodoRow } from './WidgetTypes';

const todoStorage = new LocalStorage();

@Entry(todoStorage)
@Component
struct TodoCard {
  @LocalStorageProp('title') title: string = '待办与作业';
  @LocalStorageProp('count') count: number = 0;
  @LocalStorageProp('items') items: CardTodoRow[] = [];
  @LocalStorageProp('lastRefresh') lastRefresh: string = '';

  build() {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        Text(this.title)
          .fontSize(13.5)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        if (this.count > 0) {
          Text(`${this.count} 项`)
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
          Text('今日无事一身轻')
            .fontSize(12.5)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('所有待办与作业均已完成')
            .fontSize(10)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Column({ space: 5 }) {
          ForEach(this.items.slice(0, 3), (item: CardTodoRow, idx: number) => {
            Row({ space: 8 }) {
              Column()
                .width(6)
                .height(6)
                .borderRadius(3)
                .backgroundColor(item.overdue ? $r('app.color.danger') : $r('app.color.accent'))

              Column({ space: 1 }) {
                Text(item.title)
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (item.subText !== '') {
                  Text(item.subText)
                    .fontSize(9.5)
                    .fontColor(item.overdue ? $r('app.color.danger') : $r('app.color.text_secondary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding({ left: 8, right: 8, top: 5, bottom: 5 })
            .borderRadius(9)
            .backgroundColor($r('app.color.inner_bg'))
          }, (item: CardTodoRow, idx: number) => `tdw_${idx}_${item.title}`)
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
        params: { router: 'Todos' }
      });
    })
  }
}
