import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import { computeNextBusDepartures, NextBusDeparture } from '../utils/tongji/TongjiBusSchedule';

interface BusTimetableItem {
  id: number;
  tabLabel: string;
  title: string;
  linesText: string;
  tipText: string;
  accentColor: string;
  badgeBg: string;
  image: Resource;
}

const BUS_TIMETABLES: BusTimetableItem[] = [
  {
    id: 0,
    tabLabel: '轨交 11 号线',
    title: '嘉定校区出行时刻表 · 轨交 11 号线',
    linesText: '上海汽车城短驳车 · 嘉定 112 路 · 嘉定 132 路 · 大润发(黄渡线)',
    tipText: '汽车城短驳车免费直达；红色班次仅周五开行，寒暑假另行通知',
    accentColor: '#0284C7',
    badgeBg: '#1A0284C7',
    image: $r('app.media.bus_schedule_1')
  },
  {
    id: 1,
    tabLabel: '轨交 14 号线',
    title: '嘉定校区出行时刻表 · 轨交 14 号线',
    linesText: '嘉定 DZ1 线(封浜短驳车) · 北安跨线 · 822 路',
    tipText: '受路况影响，中途站实际到站时间可能存在误差；单一票价 2 元',
    accentColor: '#7C3AED',
    badgeBg: '#1A7C3AED',
    image: $r('app.media.bus_schedule_2')
  },
  {
    id: 2,
    tabLabel: '四平路校区',
    title: '嘉定校区出行时刻表 · 四平路校区',
    linesText: '北安跨线 · 定班车 · 教师班车(嘉定—四平路)',
    tipText: '定班车现场排队免预约；学生乘教师班车需提前在「同济大学移动门户」预约',
    accentColor: '#DB2777',
    badgeBg: '#1ADB2777',
    image: $r('app.media.bus_schedule_3')
  }
];

@Builder
export function BusScheduleBuilder(_name: string, _param?: Object) {
  BusSchedulePage();
}

@Component
struct BusSchedulePage {
  pathStack: NavPathStack = new NavPathStack();
  private listScroller: Scroller = new Scroller();
  private liveTimerId: number = -1;

  @State activeIndex: number = 0;

  // 实时班车倒计时状态
  @State fromCampus: boolean = true;
  @State isWeekend: boolean = false;
  @State metroFilter: 'all' | '11号线' | '14号线' = 'all';
  @State currentClockText: string = '';
  @State nextDepartures: NextBusDeparture[] = [];

  // 全屏高清缩放查看状态
  @State previewIndex: number = -1;
  @State zoomScale: number = 1;
  @State baseScale: number = 1;
  @State offsetX: number = 0;
  @State offsetY: number = 0;
  @State lastOffsetX: number = 0;
  @State lastOffsetY: number = 0;

  aboutToAppear(): void {
    const day = new Date().getDay();
    this.isWeekend = (day === 0 || day === 6);
    this.refreshLiveDepartures();
    this.liveTimerId = setInterval(() => {
      this.refreshLiveDepartures();
    }, 15000);
  }

  aboutToDisappear(): void {
    if (this.liveTimerId !== -1) {
      clearInterval(this.liveTimerId);
      this.liveTimerId = -1;
    }
  }

  private refreshLiveDepartures(): void {
    const now = new Date();
    const hh = now.getHours().toString().padStart(2, '0');
    const mm = now.getMinutes().toString().padStart(2, '0');
    this.currentClockText = `${hh}:${mm}`;
    const nowMinutes = now.getHours() * 60 + now.getMinutes();
    this.nextDepartures = computeNextBusDepartures(
      nowMinutes,
      this.fromCampus,
      this.isWeekend,
      this.metroFilter
    );
  }

  private formatCountdownBadge(item: NextBusDeparture): string {
    if (item.endedToday) {
      return '今日停运';
    }
    if (item.minutesLeft <= 1) {
      return '即将发车';
    }
    if (item.minutesLeft < 60) {
      return `${item.minutesLeft} 分钟后`;
    }
    const hrs = Math.floor(item.minutesLeft / 60);
    const mins = item.minutesLeft % 60;
    return mins === 0 ? `${hrs} 小时后` : `${hrs}时${mins}分`;
  }

  private countdownColor(item: NextBusDeparture): string {
    if (item.endedToday) {
      return '#64748B';
    }
    if (item.minutesLeft <= 8) {
      return '#DC2626';
    }
    if (item.minutesLeft <= 20) {
      return '#D97706';
    }
    return '#0D9488';
  }

  private readableAccent(): string {
    if (BackgroundImage.darkMode && BackgroundImage.themeColor === 0) {
      return '#60A5FA';
    }
    return presetColor[BackgroundImage.themeColor].accentColor;
  }

  private resetZoom(): void {
    this.zoomScale = 1;
    this.baseScale = 1;
    this.offsetX = 0;
    this.offsetY = 0;
    this.lastOffsetX = 0;
    this.lastOffsetY = 0;
  }

  private openPreview(idx: number): void {
    this.resetZoom();
    this.previewIndex = idx;
  }

  private switchPreview(idx: number): void {
    this.resetZoom();
    this.previewIndex = idx;
    this.activeIndex = idx;
    this.listScroller.scrollToIndex(idx + 1, false);
  }

  @Builder
  liveCountdownCard() {
    Column({ space: 12 }) {
      // 标题栏 + 当前时间
      Row({ space: 8 }) {
        Column()
          .width(4)
          .height(16)
          .borderRadius(2)
          .backgroundColor(this.readableAccent())

        Column({ space: 2 }) {
          Text('嘉定实时下一班车')
            .fontSize('15.5fp')
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.normal_text'))
          Text(`当前 ${this.currentClockText} · 按最近发车自动排序`)
            .fontSize('11.5fp')
            .fontColor($r('app.color.transparent_text'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text(this.isWeekend ? '双休日' : '工作日')
          .fontSize('11.5fp')
          .fontWeight(FontWeight.Medium)
          .fontColor(this.readableAccent())
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(12)
          .backgroundColor(BackgroundImage.darkMode ? '#2260A5FA' : '#140B4EA2')
          .onClick(() => {
            this.isWeekend = !this.isWeekend;
            this.refreshLiveDepartures();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      // 方向切换 + 轨交筛选
      Row({ space: 8 }) {
        Row({ space: 4 }) {
          Text('学校出发')
            .fontSize('12fp')
            .fontWeight(this.fromCampus ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.fromCampus ? Color.White : $r('app.color.normal_text'))
            .padding({ left: 11, right: 11, top: 6, bottom: 6 })
            .borderRadius(14)
            .backgroundColor(this.fromCampus ? this.readableAccent() : Color.Transparent)
            .onClick(() => {
              this.fromCampus = true;
              this.refreshLiveDepartures();
            })

          Text('地铁返回')
            .fontSize('12fp')
            .fontWeight(!this.fromCampus ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(!this.fromCampus ? Color.White : $r('app.color.normal_text'))
            .padding({ left: 11, right: 11, top: 6, bottom: 6 })
            .borderRadius(14)
            .backgroundColor(!this.fromCampus ? this.readableAccent() : Color.Transparent)
            .onClick(() => {
              this.fromCampus = false;
              this.refreshLiveDepartures();
            })
        }
        .padding(3)
        .borderRadius(17)
        .backgroundColor(BackgroundImage.subtleBgColor)

        Blank()

        Row({ space: 5 }) {
          Text('全部')
            .fontSize('11.5fp')
            .fontWeight(this.metroFilter === 'all' ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.metroFilter === 'all' ? Color.White : $r('app.color.transparent_text'))
            .padding({ left: 8, right: 8, top: 5, bottom: 5 })
            .borderRadius(12)
            .backgroundColor(this.metroFilter === 'all' ? this.readableAccent() : BackgroundImage.subtleBgColor)
            .onClick(() => {
              this.metroFilter = 'all';
              this.refreshLiveDepartures();
            })

          Text('11号线')
            .fontSize('11.5fp')
            .fontWeight(this.metroFilter === '11号线' ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.metroFilter === '11号线' ? Color.White : $r('app.color.transparent_text'))
            .padding({ left: 8, right: 8, top: 5, bottom: 5 })
            .borderRadius(12)
            .backgroundColor(this.metroFilter === '11号线' ? '#0284C7' : BackgroundImage.subtleBgColor)
            .onClick(() => {
              this.metroFilter = '11号线';
              this.refreshLiveDepartures();
            })

          Text('14号线')
            .fontSize('11.5fp')
            .fontWeight(this.metroFilter === '14号线' ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.metroFilter === '14号线' ? Color.White : $r('app.color.transparent_text'))
            .padding({ left: 8, right: 8, top: 5, bottom: 5 })
            .borderRadius(12)
            .backgroundColor(this.metroFilter === '14号线' ? '#7C3AED' : BackgroundImage.subtleBgColor)
            .onClick(() => {
              this.metroFilter = '14号线';
              this.refreshLiveDepartures();
            })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      // 线路倒计时列表
      Column({ space: 8 }) {
        ForEach(this.nextDepartures, (dep: NextBusDeparture) => {
          Row({ space: 10 }) {
            Column()
              .width(3.5)
              .height(38)
              .borderRadius(2)
              .backgroundColor(dep.accentColor)

            Column({ space: 3 }) {
              Row({ space: 6 }) {
                Text(dep.lineName)
                  .fontSize('13.5fp')
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.normal_text'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(dep.metroLine)
                  .fontSize('10fp')
                  .fontColor(dep.accentColor)
                  .padding({ left: 5, right: 5, top: 1.5, bottom: 1.5 })
                  .borderRadius(6)
                  .backgroundColor(BackgroundImage.darkMode ? '#22FFFFFF' : '#120B4EA2')
                Text(dep.fare)
                  .fontSize('10fp')
                  .fontColor($r('app.color.transparent_text'))
              }
              .alignItems(VerticalAlign.Center)

              Text(dep.boardingStop)
                .fontSize('11fp')
                .fontColor($r('app.color.transparent_text'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              if (dep.followingTimes.length > 0) {
                Text(dep.endedToday ? dep.followingTimes[0] : `后续：${dep.followingTimes.join(' · ')}`)
                  .fontSize('10.5fp')
                  .fontColor($r('app.color.transparent_text'))
                  .maxLines(1)
              }
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Column({ space: 3 }) {
              Text(dep.endedToday ? '--:--' : dep.nextTime)
                .fontSize('16.5fp')
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.normal_text'))
                .fontFeature('"tnum" on')

              Text(this.formatCountdownBadge(dep))
                .fontSize('10.5fp')
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .padding({ left: 7, right: 7, top: 2.5, bottom: 2.5 })
                .borderRadius(8)
                .backgroundColor(this.countdownColor(dep))
            }
            .alignItems(HorizontalAlign.End)
          }
          .width('100%')
          .padding({ left: 10, right: 12, top: 9, bottom: 9 })
          .borderRadius(14)
          .backgroundColor(BackgroundImage.subtleBgColor)
          .alignItems(VerticalAlign.Center)
        }, (dep: NextBusDeparture) => `${dep.lineId}_${this.fromCampus}_${this.isWeekend}_${dep.nextTime}`)
      }
      .width('100%')
    }
    .padding({ left: 14, right: 14, top: 14, bottom: 14 })
    .width('100%')
    .borderRadius(20)
    .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
    .backgroundColor(BackgroundImage.cardBgColor)
    .border({
      width: BackgroundImage.cardBorderWidth,
      color: BackgroundImage.cardBorderColor
    })
    .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          // 顶部 3 等分同济蓝胶囊切换栏（严格按 11号线 -> 14号线 -> 四平路校区 顺序）
          Row({ space: 8 }) {
            ForEach(BUS_TIMETABLES, (item: BusTimetableItem, idx: number) => {
              Row() {
                Text(item.tabLabel)
                  .fontSize('13fp')
                  .fontWeight(this.activeIndex === idx ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor(this.activeIndex === idx ? Color.White : $r('app.color.normal_text'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .constraintSize({ minHeight: 34 })
              .padding({ top: 7, bottom: 7, left: 6, right: 6 })
              .justifyContent(FlexAlign.Center)
              .borderRadius(17)
              .backgroundColor(this.activeIndex === idx ? Color.Transparent : BackgroundImage.cardBgColor)
              .backgroundBlurStyle(this.activeIndex === idx ? undefined : BackgroundImage.cardBlurStyle)
              .border({
                width: this.activeIndex === idx ? 0 : BackgroundImage.cardBorderWidth,
                color: BackgroundImage.cardBorderColor
              })
              .linearGradient(this.activeIndex === idx ? {
                angle: 90,
                colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
              } : undefined)
              .shadow(this.activeIndex === idx ? ShadowStyle.OUTER_DEFAULT_XS : undefined)
              .onClick(() => {
                this.activeIndex = idx;
                this.listScroller.scrollToIndex(idx + 1, true);
              })
            }, (item: BusTimetableItem) => `bus_tab_${item.id}`)
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 8, bottom: 10 })

          // 实时倒计时 + 三张高清完整时刻表
          List({ space: 14, scroller: this.listScroller }) {
            ListItem() {
              this.liveCountdownCard()
            }

            ForEach(BUS_TIMETABLES, (item: BusTimetableItem, idx: number) => {
              ListItem() {
                Column({ space: 10 }) {
                  // 卡片头部：线路色强调条 + 标题 + 顺序号 + 放大按钮
                  Row({ space: 8 }) {
                    Column()
                      .width(4)
                      .height(16)
                      .borderRadius(2)
                      .backgroundColor(item.accentColor)

                    Column({ space: 2 }) {
                      Text(item.title)
                        .fontSize('15fp')
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.normal_text'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(item.linesText)
                        .fontSize('11.5fp')
                        .fontColor($r('app.color.transparent_text'))
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                    .alignItems(HorizontalAlign.Start)
                    .layoutWeight(1)

                    Text('高清放大')
                      .fontSize('11.5fp')
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.readableAccent())
                      .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                      .borderRadius(12)
                      .backgroundColor(BackgroundImage.darkMode ? '#225CA4FF' : '#120B4EA2')
                      .onClick(() => this.openPreview(idx))
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)

                  // 关键出行提示条
                  Row({ space: 6 }) {
                    Text(`${idx + 1}/3`)
                      .fontSize('10.5fp')
                      .fontWeight(FontWeight.Bold)
                      .fontColor(item.accentColor)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .borderRadius(6)
                      .backgroundColor(item.badgeBg)

                    Text(item.tipText)
                      .fontSize('11.5fp')
                      .lineHeight('16fp')
                      .fontColor($r('app.color.transparent_text'))
                      .layoutWeight(1)
                  }
                  .width('100%')
                  .padding({ left: 10, right: 10, top: 7, bottom: 7 })
                  .borderRadius(10)
                  .backgroundColor(BackgroundImage.subtleBgColor)
                  .alignItems(VerticalAlign.Center)

                  // 洁净版无水印时刻表（深色模式柔化内框与亮度，夜间查车不刺眼）
                  Column() {
                    Image(item.image)
                      .width('100%')
                      .objectFit(ImageFit.Contain)
                      .borderRadius(10)
                      .brightness(BackgroundImage.darkMode ? 0.88 : 1.0)
                      .draggable(false)
                  }
                  .width('100%')
                  .padding(6)
                  .borderRadius(14)
                  .backgroundColor(BackgroundImage.darkMode ? '#E2E8F0' : '#FFFFFF')
                  .border({
                    width: 0.8,
                    color: BackgroundImage.darkMode ? '#33FFFFFF' : '#140B4EA2'
                  })
                  .onClick(() => this.openPreview(idx))

                  Text('轻点时刻表图片可全屏双指缩放查看具体班次')
                    .fontSize('11fp')
                    .fontColor($r('app.color.transparent_text'))
                    .width('100%')
                    .textAlign(TextAlign.Center)
                }
                .padding({ left: 14, right: 14, top: 14, bottom: 12 })
                .width('100%')
                .borderRadius(20)
                .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
                .backgroundColor(BackgroundImage.cardBgColor)
                .border({
                  width: BackgroundImage.cardBorderWidth,
                  color: BackgroundImage.cardBorderColor
                })
                .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)
              }
            }, (item: BusTimetableItem) => `bus_card_${item.id}`)
          }
          .layoutWeight(1)
          .width('100%')
          .padding({ left: 12, right: 12 })
          .contentEndOffset(28)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
          .onScrollIndex((start: number) => {
            if (start >= 1 && start <= BUS_TIMETABLES.length) {
              this.activeIndex = start - 1;
            }
          })
        }
        .width('100%')
        .height('100%')

        // 全屏高清缩放查看器（支持双指缩放、双击放大/还原、拖拽平移与底部切换）
        if (this.previewIndex >= 0 && this.previewIndex < BUS_TIMETABLES.length) {
          Column() {
            Row({ space: 10 }) {
              Text(`${this.previewIndex + 1}/3  ${BUS_TIMETABLES[this.previewIndex].tabLabel}`)
                .fontSize('15fp')
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .layoutWeight(1)

              Text(`${Math.round(this.zoomScale * 100)}%`)
                .fontSize('12fp')
                .fontColor('#CCFFFFFF')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .borderRadius(10)
                .backgroundColor('#26FFFFFF')
                .onClick(() => this.resetZoom())

              Button('关闭')
                .fontSize('13fp')
                .fontColor(Color.White)
                .backgroundColor('#33FFFFFF')
                .height(32)
                .borderRadius(16)
                .onClick(() => {
                  this.previewIndex = -1;
                  this.resetZoom();
                })
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 10 })

            Stack() {
              Image(BUS_TIMETABLES[this.previewIndex].image)
                .width('96%')
                .objectFit(ImageFit.Contain)
                .borderRadius(8)
                .backgroundColor(BackgroundImage.darkMode ? '#E2E8F0' : '#FFFFFF')
                .brightness(BackgroundImage.darkMode ? 0.90 : 1.0)
                .padding(4)
                .scale({ x: this.zoomScale, y: this.zoomScale })
                .translate({ x: this.offsetX, y: this.offsetY })
                .gesture(
                  GestureGroup(
                    GestureMode.Parallel,
                    PinchGesture({ fingers: 2 })
                      .onActionStart(() => {
                        this.baseScale = this.zoomScale;
                      })
                      .onActionUpdate((event: GestureEvent) => {
                        const next = this.baseScale * event.scale;
                        this.zoomScale = Math.max(1, Math.min(3.5, next));
                        if (this.zoomScale <= 1.02) {
                          this.offsetX = 0;
                          this.offsetY = 0;
                        }
                      }),
                    PanGesture()
                      .onActionStart(() => {
                        this.lastOffsetX = this.offsetX;
                        this.lastOffsetY = this.offsetY;
                      })
                      .onActionUpdate((event: GestureEvent) => {
                        if (this.zoomScale > 1.05) {
                          this.offsetX = this.lastOffsetX + event.offsetX;
                          this.offsetY = this.lastOffsetY + event.offsetY;
                        }
                      }),
                    TapGesture({ count: 2 })
                      .onAction(() => {
                        if (this.zoomScale > 1.2) {
                          this.resetZoom();
                        } else {
                          this.zoomScale = 2.2;
                          this.baseScale = 2.2;
                        }
                      })
                  )
                )
            }
            .layoutWeight(1)
            .width('100%')
            .clip(true)

            Row({ space: 8 }) {
              ForEach(BUS_TIMETABLES, (item: BusTimetableItem, idx: number) => {
                Button(item.tabLabel)
                  .layoutWeight(1)
                  .height(34)
                  .fontSize('12.5fp')
                  .fontColor(Color.White)
                  .backgroundColor(this.previewIndex === idx ? '#2078F0' : '#26FFFFFF')
                  .borderRadius(17)
                  .onClick(() => this.switchPreview(idx))
              }, (item: BusTimetableItem) => `preview_tab_${item.id}`)
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 10, bottom: 20 })
          }
          .width('100%')
          .height('100%')
          .backgroundColor('#F00A101C')
          .transition(TransitionEffect.OPACITY.animation({ duration: 180, curve: Curve.EaseOut }))
        }
      }
      .width('100%')
      .height('100%')
    }
    .title('时刻表', {
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .backButtonIcon($r('app.media.close'))
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
    .onBackPressed(() => {
      if (this.previewIndex >= 0) {
        this.previewIndex = -1;
        this.resetZoom();
        return true;
      }
      return false;
    })
  }
}
