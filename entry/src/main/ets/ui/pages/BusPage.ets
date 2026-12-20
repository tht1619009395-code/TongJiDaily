import AppState from '../../core/store/AppState';
import { BusDepartureItem, queryUpcomingBuses } from '../../core/tongji/TongjiBusEngine';
import { NativeImageModal, SectionTitleBar, SegmentedPill } from '../components/CommonWidgets';

interface TimetableImageItem {
  title: string;
  src: Resource;
}

const TIMETABLE_IMAGES: TimetableImageItem[] = [
  { title: '嘉定校区班车总表 (一)', src: $r('app.media.bus_schedule_1') },
  { title: '嘉定校区班车总表 (二)', src: $r('app.media.bus_schedule_2') },
  { title: '嘉定校区班车总表 (三)', src: $r('app.media.bus_schedule_3') }
];

@Builder
export function BusPageBuilder() {
  BusPage()
}

@ComponentV2
export struct BusPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local dirIdx: number = 0; // 0=学校出发, 1=返回学校
  @Local dayIdx: number = 0; // 0=工作日, 1=双休节假
  @Local metroIdx: number = 0; // 0=全部, 1=11号线, 2=14号线
  @Local previewSrc: ResourceStr = '';
  @Local showPreview: boolean = false;

  aboutToAppear(): void {
    const day = new Date(AppState.tickStamp).getDay();
    this.dayIdx = (day === 0 || day === 6) ? 1 : 0;
  }

  private departures(): BusDepartureItem[] {
    const now = new Date(AppState.tickStamp);
    const nowMin = now.getHours() * 60 + now.getMinutes();
    const metroOptions = ['全部', '11号线', '14号线'];
    return queryUpcomingBuses(nowMin, this.dayIdx === 1, this.dirIdx === 0, metroOptions[this.metroIdx]);
  }

  private currentClock(): string {
    const d = new Date(AppState.tickStamp);
    return `${d.getHours().toString().padStart(2, '0')}:${d.getMinutes().toString().padStart(2, '0')}`;
  }

  build() {
    NavDestination() {
      Stack() {
        Scroll() {
          Column({ space: 12 }) {
            // 筛选器面板
            Column({ space: 8 }) {
              SegmentedPill({
                options: ['学校出发 → 地铁站', '地铁站 → 返回学校'],
                selectedIndex: this.dirIdx,
                onSelect: (idx: number) => { this.dirIdx = idx; }
              })
              Row({ space: 8 }) {
                Column() {
                  SegmentedPill({
                    options: ['工作日', '双休/节假'],
                    selectedIndex: this.dayIdx,
                    onSelect: (idx: number) => { this.dayIdx = idx; }
                  })
                }
                .layoutWeight(1)

                Column() {
                  SegmentedPill({
                    options: ['全部', '11号线', '14号线'],
                    selectedIndex: this.metroIdx,
                    onSelect: (idx: number) => { this.metroIdx = idx; }
                  })
                }
                .layoutWeight(1.3)
              }
              .width('100%')
            }
            .width('100%')
            .padding(14)
            .borderRadius(20)
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.7, color: $r('app.color.card_border') })

            // 实时发车倒计时
            Column({ space: 10 }) {
              SectionTitleBar({ title: '实时发车倒计时', badge: `当前 ${this.currentClock()}` })
              ForEach(this.departures(), (item: BusDepartureItem) => {
                Column({ space: 8 }) {
                  Row({ space: 10 }) {
                    Column({ space: 3 }) {
                      Row({ space: 6 }) {
                        Text(item.lineName)
                          .fontSize(15.5)
                          .fontWeight(FontWeight.Bold)
                          .fontColor($r('app.color.text_primary'))
                        Text(item.metroLine)
                          .fontSize(10.5)
                          .fontWeight(FontWeight.Bold)
                          .fontColor($r('app.color.accent'))
                          .backgroundColor($r('app.color.accent_soft'))
                          .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                          .borderRadius(6)
                        Text(item.fare)
                          .fontSize(10.5)
                          .fontColor($r('app.color.text_secondary'))
                      }
                      Text(`上车点：${item.boardingStop}`)
                        .fontSize(12)
                        .fontColor($r('app.color.text_secondary'))
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Column({ space: 2 }) {
                      Text(item.endedToday ? '已停运' : (item.minutesLeft === 0 ? '即将发车' : `${item.minutesLeft} 分钟`))
                        .fontSize(15)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(item.endedToday ? $r('app.color.text_secondary') : (item.minutesLeft <= 10 ? $r('app.color.danger') : $r('app.color.accent')))
                      Text(item.endedToday ? '明天见' : `下班 ${item.nextTime}`)
                        .fontSize(11)
                        .fontColor($r('app.color.text_secondary'))
                    }
                    .alignItems(HorizontalAlign.End)
                  }
                  .width('100%')

                  if (item.followingTimes.length > 0) {
                    Text(`后续班次：${item.followingTimes.join('  ·  ')}`)
                      .fontSize(11.5)
                      .fontColor($r('app.color.text_secondary'))
                      .width('100%')
                      .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                      .borderRadius(10)
                      .backgroundColor($r('app.color.card_bg'))
                  }
                }
                .width('100%')
                .padding(13)
                .borderRadius(15)
                .backgroundColor($r('app.color.inner_bg'))
              }, (item: BusDepartureItem) => `bus_${item.lineId}_${item.nextTime}_${this.dirIdx}_${this.dayIdx}`)
            }
            .width('100%')
            .padding(16)
            .borderRadius(20)
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.7, color: $r('app.color.card_border') })

            // 高清时刻表原图（自研手势缩放看图器，零第三方 HAR）
            Column({ space: 10 }) {
              SectionTitleBar({ title: '官方高清时刻表原图', badge: '双指缩放' })
              ForEach(TIMETABLE_IMAGES, (img: TimetableImageItem) => {
                Column({ space: 6 }) {
                  Text(img.title)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                    .width('100%')
                  Image(img.src)
                    .width('100%')
                    .height(175)
                    .objectFit(ImageFit.Cover)
                    .borderRadius(12)
                    .onClick(() => {
                      this.previewSrc = img.src;
                      this.showPreview = true;
                    })
                }
                .width('100%')
                .padding(10)
                .borderRadius(14)
                .backgroundColor($r('app.color.inner_bg'))
              }, (img: TimetableImageItem) => `tt_${img.title}`)
            }
            .width('100%')
            .padding(16)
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

        if (this.showPreview) {
          NativeImageModal({
            src: this.previewSrc,
            onClose: () => { this.showPreview = false; }
          })
        }
      }
      .width('100%')
      .height('100%')
    }
    .title('嘉定班车与时刻表')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
