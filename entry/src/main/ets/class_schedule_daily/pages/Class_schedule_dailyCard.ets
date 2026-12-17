import {
  CARD_DIM_2X2,
  CARD_DIM_4X4,
  ScheduleCardCourseItem,
  STATUS_ENDED,
  STATUS_IN_SESSION,
  STATUS_NEXT
} from '../viewmodel/ScheduleCardTypes';

let localStorage = new LocalStorage();

@Entry(localStorage)
@Component
struct Class_schedule_dailyCard {
  @LocalStorageProp('title') title: string = '今明课程';
  @LocalStorageProp('weekLabel') weekLabel: string = '';
  @LocalStorageProp('todayDateLabel') todayDateLabel: string = '今日';
  @LocalStorageProp('tomorrowDateLabel') tomorrowDateLabel: string = '明日';
  @LocalStorageProp('todayShortLabel') todayShortLabel: string = '今日';
  @LocalStorageProp('tomorrowShortLabel') tomorrowShortLabel: string = '明日';
  @LocalStorageProp('todayCourse') todayCourse: ScheduleCardCourseItem[] = [];
  @LocalStorageProp('tomorrowCourse') tomorrowCourse: ScheduleCardCourseItem[] = [];
  @LocalStorageProp('todayCount') todayCount: number = 0;
  @LocalStorageProp('tomorrowCount') tomorrowCount: number = 0;
  @LocalStorageProp('count') count: number = 0;
  @LocalStorageProp('nextHint') nextHint: string = '';
  @LocalStorageProp('lastRefresh') lastRefresh: string = '';
  @LocalStorageProp('formDimension') formDimension: number = 3;
  @LocalStorageProp('activeTab') activeTab: number = 0;

  private openSchedulePage(): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: { message: 'open schedule', router: 'Schedule' }
    });
  }

  private triggerRefresh(): void {
    postCardAction(this, {
      action: 'message',
      params: { msgTest: 'schedule', action: 'refreshSchedule' }
    });
  }

  private switchCompactTab(tab: number): void {
    postCardAction(this, {
      action: 'message',
      params: { action: 'switchTab', tab: tab }
    });
  }

  private statusBadgeText(status: number): string {
    if (status === STATUS_IN_SESSION) {
      return '上课中';
    }
    if (status === STATUS_NEXT) {
      return '下节';
    }
    if (status === STATUS_ENDED) {
      return '已结束';
    }
    return '';
  }

  private isLargeCard(): boolean {
    return this.formDimension === CARD_DIM_4X4;
  }

  private isCompactCard(): boolean {
    return this.formDimension === CARD_DIM_2X2;
  }

  @Builder
  courseCardRow(course: ScheduleCardCourseItem, showTeacher: boolean) {
    Row({ space: 6 }) {
      Column()
        .width(3.5)
        .height(showTeacher ? 42 : 30)
        .borderRadius(2)
        .backgroundColor(course.color || '#0B4EA2')
        .opacity(course.status === STATUS_ENDED ? 0.45 : 1)

      Column({ space: 2 }) {
        Row({ space: 4 }) {
          Text(course.name)
            .fontSize(showTeacher ? 12.5 : 11.5)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.normal_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          if (this.statusBadgeText(course.status) !== '') {
            Text(this.statusBadgeText(course.status))
              .fontSize(9)
              .fontWeight(FontWeight.Medium)
              .fontColor(course.status === STATUS_ENDED ? $r('app.color.transparent_text') : Color.White)
              .backgroundColor(
                course.status === STATUS_IN_SESSION
                  ? $r('app.color.green')
                  : (course.status === STATUS_NEXT ? $r('app.color.active_text') : $r('app.color.grid_border'))
              )
              .padding({ left: 4, right: 4, top: 1, bottom: 1 })
              .borderRadius(4)
              .maxLines(1)
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        if (showTeacher) {
          Text(course.periodLabel !== '' ? `${course.periodLabel} · ${course.timeRange}` : course.timeRange)
            .fontSize(10.5)
            .fontColor($r('app.color.transparent_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          if (course.location !== '' || course.teacher !== '') {
            Text(
              course.location !== '' && course.teacher !== ''
                ? `${course.location} · ${course.teacher}`
                : (course.location !== '' ? course.location : course.teacher)
            )
              .fontSize(10.5)
              .fontColor($r('app.color.transparent_text'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        } else {
          Text(
            course.location !== ''
              ? `${course.timeRange} · ${course.location}`
              : (course.periodLabel !== '' ? `${course.periodLabel} ${course.timeRange}` : course.timeRange)
          )
            .fontSize(10)
            .fontColor($r('app.color.transparent_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 7, right: 7, top: showTeacher ? 7 : 5, bottom: showTeacher ? 7 : 5 })
    .borderRadius(10)
    .backgroundColor($r('app.color.help_context'))
    .border({ width: 0.5, color: $r('app.color.grid_border') })
    .opacity(course.status === STATUS_ENDED ? 0.62 : 1)
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  emptyDayView(isToday: boolean) {
    Column({ space: 4 }) {
      if (this.isLargeCard()) {
        Image($r('app.media.no_course_today'))
          .height(38)
          .objectFit(ImageFit.Contain)
          .interpolation(ImageInterpolation.Medium)
          .opacity(0.9)
      }
      Text(isToday ? '今日无课' : '明日无课')
        .fontSize(11.5)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.normal_text'))
        .opacity(0.8)
      Text(isToday ? '好好休息一下吧' : '可自由安排时间')
        .fontSize(10)
        .fontColor($r('app.color.transparent_text'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding({ top: 6, bottom: 6 })
  }

  // 直接读取 this.* 响应式属性（严禁通过按值 @Builder 参数传递 @LocalStorageProp，否则 FormBindingData 到达后不会触发刷新）
  @Builder
  todayColumn() {
    Column({ space: 5 }) {
      Row({ space: 4 }) {
        Column()
          .width(6)
          .height(6)
          .borderRadius(3)
          .backgroundColor($r('app.color.green'))

        Text(this.todayDateLabel)
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.green'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        Text(`${this.todayCount}节`)
          .fontSize(9.5)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.green'))
          .backgroundColor($r('app.color.list_item_count_background'))
          .padding({ left: 5, right: 5, top: 1, bottom: 1 })
          .borderRadius(6)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.todayCourse.length === 0) {
        this.emptyDayView(true)
      } else {
        List({ space: this.isLargeCard() ? 6 : 4 }) {
          ForEach(this.todayCourse, (course: ScheduleCardCourseItem, idx: number) => {
            ListItem() {
              this.courseCardRow(course, this.isLargeCard())
            }
            .width('100%')
          }, (course: ScheduleCardCourseItem, idx: number) =>
            `t_${idx}_${course.name}_${course.timeRange}_${course.status}_${this.formDimension}`
          )
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .layoutWeight(1)
    .height('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  tomorrowColumn() {
    Column({ space: 5 }) {
      Row({ space: 4 }) {
        Column()
          .width(6)
          .height(6)
          .borderRadius(3)
          .backgroundColor($r('app.color.active_text'))

        Text(this.tomorrowDateLabel)
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.active_text'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        Text(`${this.tomorrowCount}节`)
          .fontSize(9.5)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.active_text'))
          .backgroundColor($r('app.color.list_item_count_background'))
          .padding({ left: 5, right: 5, top: 1, bottom: 1 })
          .borderRadius(6)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.tomorrowCourse.length === 0) {
        this.emptyDayView(false)
      } else {
        List({ space: this.isLargeCard() ? 6 : 4 }) {
          ForEach(this.tomorrowCourse, (course: ScheduleCardCourseItem, idx: number) => {
            ListItem() {
              this.courseCardRow(course, this.isLargeCard())
            }
            .width('100%')
          }, (course: ScheduleCardCourseItem, idx: number) =>
            `m_${idx}_${course.name}_${course.timeRange}_${course.status}_${this.formDimension}`
          )
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .layoutWeight(1)
    .height('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  wideHeader() {
    Row({ space: 6 }) {
      Text(this.title || '今明课程')
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.normal_text'))
        .maxLines(1)

      if (this.weekLabel !== '') {
        Text(this.weekLabel)
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.active_text'))
          .backgroundColor($r('app.color.list_item_count_background'))
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .borderRadius(8)
          .maxLines(1)
      }

      Blank()

      if (this.lastRefresh !== '') {
        Text(this.lastRefresh)
          .fontSize(10)
          .fontColor($r('app.color.transparent_text'))
          .maxLines(1)
      }

      Row() {
        Image($r('app.media.refresh'))
          .width(15)
          .height(15)
          .objectFit(ImageFit.Contain)
      }
      .width(24)
      .height(24)
      .borderRadius(12)
      .backgroundColor($r('app.color.help_context'))
      .justifyContent(FlexAlign.Center)
      .onClick(() => {
        this.triggerRefresh();
      })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  compactCardLayout() {
    Column({ space: 5 }) {
      Row({ space: 4 }) {
        Row({ space: 2 }) {
          Text(`今${this.todayCount}`)
            .fontSize(10.5)
            .fontWeight(this.activeTab === 0 ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.activeTab === 0 ? Color.White : $r('app.color.transparent_text'))
            .backgroundColor(this.activeTab === 0 ? $r('app.color.green') : Color.Transparent)
            .padding({ left: 7, right: 7, top: 3, bottom: 3 })
            .borderRadius(9)
            .onClick(() => {
              this.switchCompactTab(0);
            })

          Text(`明${this.tomorrowCount}`)
            .fontSize(10.5)
            .fontWeight(this.activeTab === 1 ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.activeTab === 1 ? Color.White : $r('app.color.transparent_text'))
            .backgroundColor(this.activeTab === 1 ? $r('app.color.active_text') : Color.Transparent)
            .padding({ left: 7, right: 7, top: 3, bottom: 3 })
            .borderRadius(9)
            .onClick(() => {
              this.switchCompactTab(1);
            })
        }
        .padding(2)
        .borderRadius(11)
        .backgroundColor($r('app.color.help_context'))

        Blank()

        Row() {
          Image($r('app.media.refresh'))
            .width(14)
            .height(14)
            .objectFit(ImageFit.Contain)
        }
        .width(22)
        .height(22)
        .borderRadius(11)
        .backgroundColor($r('app.color.help_context'))
        .justifyContent(FlexAlign.Center)
        .onClick(() => {
          this.triggerRefresh();
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text(
        this.weekLabel !== ''
          ? `${this.weekLabel} · ${this.activeTab === 0 ? this.todayShortLabel : this.tomorrowShortLabel}`
          : (this.activeTab === 0 ? this.todayDateLabel : this.tomorrowDateLabel)
      )
        .fontSize(10)
        .fontColor($r('app.color.transparent_text'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')

      if (this.activeTab === 0) {
        if (this.todayCourse.length === 0) {
          this.emptyDayView(true)
        } else {
          List({ space: 4 }) {
            ForEach(
              this.todayCourse,
              (course: ScheduleCardCourseItem, idx: number) => {
                ListItem() {
                  this.courseCardRow(course, false)
                }
                .width('100%')
              },
              (course: ScheduleCardCourseItem, idx: number) =>
                `c0_${idx}_${course.name}_${course.timeRange}_${course.status}`
            )
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        }
      } else {
        if (this.tomorrowCourse.length === 0) {
          this.emptyDayView(false)
        } else {
          List({ space: 4 }) {
            ForEach(
              this.tomorrowCourse,
              (course: ScheduleCardCourseItem, idx: number) => {
                ListItem() {
                  this.courseCardRow(course, false)
                }
                .width('100%')
              },
              (course: ScheduleCardCourseItem, idx: number) =>
                `c1_${idx}_${course.name}_${course.timeRange}_${course.status}`
            )
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        }
      }
    }
    .width('100%')
    .height('100%')
    .padding(10)
  }

  @Builder
  wideCardLayout() {
    Column({ space: this.isLargeCard() ? 8 : 6 }) {
      this.wideHeader()

      if (this.isLargeCard() && this.nextHint !== '') {
        Row({ space: 6 }) {
          Column()
            .width(6)
            .height(6)
            .borderRadius(3)
            .backgroundColor($r('app.color.active_text'))

          Text(this.nextHint)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.active_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 8, right: 8, top: 5, bottom: 5 })
        .borderRadius(8)
        .backgroundColor($r('app.color.list_item_count_background'))
        .alignItems(VerticalAlign.Center)
      }

      Row() {
        this.todayColumn()

        Divider()
          .vertical(true)
          .strokeWidth(1)
          .color($r('app.color.grid_border'))
          .margin({ left: 7, right: 7, top: 2, bottom: 2 })

        this.tomorrowColumn()
      }
      .width('100%')
      .layoutWeight(1)
      .alignItems(VerticalAlign.Top)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 12, right: 12, top: 10, bottom: 10 })
  }

  build() {
    Column() {
      if (this.isCompactCard()) {
        this.compactCardLayout()
      } else {
        this.wideCardLayout()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.grid_background'))
    .onClick(() => {
      this.openSchedulePage();
    })
  }
}
