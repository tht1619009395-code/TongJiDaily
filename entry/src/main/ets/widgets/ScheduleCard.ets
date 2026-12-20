import {
  CardCourseRow,
  WIDGET_STATUS_ACTIVE,
  WIDGET_STATUS_ENDED,
  WIDGET_STATUS_NEXT
} from './WidgetTypes';

const cardStorage = new LocalStorage();

/**
 * 同济绳网 V2.0.0 桌面与负一屏「今明课程」服务卡片（2×2 / 2×4 / 4×4）
 * 严格直接读取 this.@LocalStorageProp，确保 FormBindingData 异步到达时 100% 响应式刷新。
 */
@Entry(cardStorage)
@Component
struct ScheduleCard {
  @LocalStorageProp('title') title: string = '今明课程';
  @LocalStorageProp('weekLabel') weekLabel: string = '同济校历';
  @LocalStorageProp('todayShortLabel') todayShortLabel: string = '今日';
  @LocalStorageProp('tomorrowShortLabel') tomorrowShortLabel: string = '明日';
  @LocalStorageProp('todayCourse') todayCourse: CardCourseRow[] = [];
  @LocalStorageProp('tomorrowCourse') tomorrowCourse: CardCourseRow[] = [];
  @LocalStorageProp('todayCount') todayCount: number = 0;
  @LocalStorageProp('tomorrowCount') tomorrowCount: number = 0;
  @LocalStorageProp('nextHint') nextHint: string = '点击进入同济绳网查看课表';
  @LocalStorageProp('lastRefresh') lastRefresh: string = '';
  @LocalStorageProp('formDimension') formDimension: number = 3; // 2=2x2, 3=2x4, 4=4x4
  @LocalStorageProp('activeTab') activeTab: number = 0;

  private openScheduleApp(): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: { router: 'Schedule' }
    });
  }

  private triggerRefresh(): void {
    postCardAction(this, {
      action: 'message',
      params: { action: 'refresh' }
    });
  }

  private switchTab(tab: number): void {
    postCardAction(this, {
      action: 'message',
      params: { action: 'switchTab', tab: tab }
    });
  }

  @Builder
  courseRow(item: CardCourseRow) {
    Row({ space: 6 }) {
      Column()
        .width(3)
        .height(24)
        .borderRadius(2)
        .backgroundColor(item.color || '#0B4EA2')
        .opacity(item.status === WIDGET_STATUS_ENDED ? 0.35 : 1)

      Column({ space: 1 }) {
        Row({ space: 4 }) {
          Text(item.name)
            .fontSize(11.5)
            .fontWeight(FontWeight.Bold)
            .fontColor(item.status === WIDGET_STATUS_ENDED ? $r('app.color.text_secondary') : $r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          if (item.status === WIDGET_STATUS_ACTIVE || item.status === WIDGET_STATUS_NEXT) {
            Text(item.status === WIDGET_STATUS_ACTIVE ? '上课中' : '下节')
              .fontSize(8.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .backgroundColor(item.status === WIDGET_STATUS_ACTIVE ? $r('app.color.success') : $r('app.color.accent'))
              .padding({ left: 4, right: 4, top: 1, bottom: 1 })
              .borderRadius(4)
          }
        }
        .width('100%')

        Text(`${item.timeRange}${item.location ? ' · ' + item.location : ''}`)
          .fontSize(9.5)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 6, right: 6, top: 4, bottom: 4 })
    .borderRadius(8)
    .backgroundColor($r('app.color.inner_bg'))
  }

  @Builder
  todayColumn() {
    Column({ space: 5 }) {
      Row({ space: 4 }) {
        Column().width(6).height(6).borderRadius(3).backgroundColor($r('app.color.success'))
        Text(this.todayShortLabel)
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.success'))
          .layoutWeight(1)
          .maxLines(1)
        Text(`${this.todayCount}节`)
          .fontSize(9.5)
          .fontColor($r('app.color.text_secondary'))
          .backgroundColor($r('app.color.inner_bg'))
          .padding({ left: 5, right: 5, top: 1, bottom: 1 })
          .borderRadius(6)
      }
      .width('100%')

      if (this.todayCourse.length === 0) {
        Column({ space: 3 }) {
          Text('今日无课')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('好好休息一下吧')
            .fontSize(10)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        ForEach(this.todayCourse.slice(0, 5), (item: CardCourseRow, idx: number) => {
          this.courseRow(item)
        }, (item: CardCourseRow, idx: number) => `t4_${idx}_${item.name}_${item.timeRange}_${item.status}`)
      }
    }
    .layoutWeight(1)
    .height('100%')
    .padding(6)
    .borderRadius(12)
    .backgroundColor($r('app.color.page_bg'))
  }

  @Builder
  tomorrowColumn() {
    Column({ space: 5 }) {
      Row({ space: 4 }) {
        Column().width(6).height(6).borderRadius(3).backgroundColor($r('app.color.accent'))
        Text(this.tomorrowShortLabel)
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.accent'))
          .layoutWeight(1)
          .maxLines(1)
        Text(`${this.tomorrowCount}节`)
          .fontSize(9.5)
          .fontColor($r('app.color.text_secondary'))
          .backgroundColor($r('app.color.inner_bg'))
          .padding({ left: 5, right: 5, top: 1, bottom: 1 })
          .borderRadius(6)
      }
      .width('100%')

      if (this.tomorrowCourse.length === 0) {
        Column({ space: 3 }) {
          Text('明日无课')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('可自由安排时间')
            .fontSize(10)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        ForEach(this.tomorrowCourse.slice(0, 5), (item: CardCourseRow, idx: number) => {
          this.courseRow(item)
        }, (item: CardCourseRow, idx: number) => `m4_${idx}_${item.name}_${item.timeRange}`)
      }
    }
    .layoutWeight(1)
    .height('100%')
    .padding(6)
    .borderRadius(12)
    .backgroundColor($r('app.color.page_bg'))
  }

  build() {
    Column({ space: 6 }) {
      // 顶部栏
      Row({ space: 6 }) {
        Text(this.title)
          .fontSize(13.5)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text(this.weekLabel)
          .fontSize(9.5)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent'))
          .backgroundColor($r('app.color.accent_soft'))
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .borderRadius(999)
          .maxLines(1)
        Blank()
        if (this.formDimension !== 4) {
          Row({ space: 3 }) {
            Text(`今${this.todayCount}`)
              .fontSize(9.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.activeTab === 0 ? Color.White : $r('app.color.text_secondary'))
              .backgroundColor(this.activeTab === 0 ? $r('app.color.accent') : $r('app.color.inner_bg'))
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(7)
              .onClick(() => { this.switchTab(0); })
            Text(`明${this.tomorrowCount}`)
              .fontSize(9.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.activeTab === 1 ? Color.White : $r('app.color.text_secondary'))
              .backgroundColor(this.activeTab === 1 ? $r('app.color.accent') : $r('app.color.inner_bg'))
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(7)
              .onClick(() => { this.switchTab(1); })
          }
        } else if (this.lastRefresh !== '') {
          Text(this.lastRefresh)
            .fontSize(9.5)
            .fontColor($r('app.color.text_secondary'))
        }

        Image($r('app.media.refresh'))
          .width(15)
          .height(15)
          .opacity(0.75)
          .onClick(() => { this.triggerRefresh(); })
      }
      .width('100%')

      // 下一节 / 状态提示条
      Text(`• ${this.nextHint}`)
        .fontSize(10.5)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.accent'))
        .backgroundColor($r('app.color.accent_soft'))
        .width('100%')
        .padding({ left: 8, right: 8, top: 4, bottom: 4 })
        .borderRadius(8)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      // 主体区域：4×4 双栏同屏，2×2 / 2×4 单栏可切换
      if (this.formDimension === 4) {
        Row({ space: 6 }) {
          this.todayColumn()
          this.tomorrowColumn()
        }
        .width('100%')
        .layoutWeight(1)
      } else if (this.activeTab === 0) {
        if (this.todayCourse.length === 0) {
          Column({ space: 2 }) {
            Text('今日无课')
              .fontSize(12.5)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            Text(this.tomorrowCount > 0 ? `明日有 ${this.tomorrowCount} 节课，点击右上角「明」切换查看` : '今明均无课，享受好时光')
              .fontSize(10)
              .fontColor($r('app.color.text_secondary'))
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          Column({ space: 4 }) {
            ForEach(this.todayCourse.slice(0, this.formDimension === 2 ? 2 : 3), (item: CardCourseRow, idx: number) => {
              this.courseRow(item)
            }, (item: CardCourseRow, idx: number) => `t2_${idx}_${item.name}_${item.timeRange}_${item.status}`)
          }
          .width('100%')
          .layoutWeight(1)
        }
      } else {
        if (this.tomorrowCourse.length === 0) {
          Column({ space: 2 }) {
            Text('明日无课')
              .fontSize(12.5)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            Text('可自由安排学习与休息时间')
              .fontSize(10)
              .fontColor($r('app.color.text_secondary'))
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          Column({ space: 4 }) {
            ForEach(this.tomorrowCourse.slice(0, this.formDimension === 2 ? 2 : 3), (item: CardCourseRow, idx: number) => {
              this.courseRow(item)
            }, (item: CardCourseRow, idx: number) => `m2_${idx}_${item.name}_${item.timeRange}`)
          }
          .width('100%')
          .layoutWeight(1)
        }
      }
    }
    .width('100%')
    .height('100%')
    .padding(12)
    .backgroundColor($r('app.color.card_bg'))
    .onClick(() => { this.openScheduleApp(); })
  }
}
