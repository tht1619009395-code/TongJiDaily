import { Want } from '@kit.AbilityKit';
import { formInfo, formProvider } from '@kit.FormKit';
import { APP_BUNDLE_NAME } from '../../core/models/AppModels';
import {
  buildScheduleWidgetPayload,
  FORM_NAME_EXAM,
  FORM_NAME_SCHEDULE,
  FORM_NAME_TODO,
  pushWidgetsUpdate,
  ScheduleWidgetPayload,
  WidgetCourseItem
} from '../../core/system/FormBridge';
import { SectionTitleBar, SegmentedPill } from '../components/CommonWidgets';

const DIM_VALUES: number[] = [
  formInfo.FormDimension.Dimension_2_2,
  formInfo.FormDimension.Dimension_2_4,
  formInfo.FormDimension.Dimension_4_4
];

@Builder
export function WidgetsPageBuilder() {
  WidgetsPage()
}

@ComponentV2
export struct WidgetsPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local dimIdx: number = 1; // 默认 2x4
  @Local previewTab: number = 0; // 0=今日, 1=明日
  @Local payload: ScheduleWidgetPayload = buildScheduleWidgetPayload(formInfo.FormDimension.Dimension_2_4, 0);

  aboutToAppear(): void {
    this.reloadPreview();
  }

  private toast(msg: string): void {
    this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2200 });
  }

  private reloadPreview(): void {
    this.payload = buildScheduleWidgetPayload(DIM_VALUES[this.dimIdx], this.previewTab);
  }

  private openSystemFormManager(formName: string, dimension: number): void {
    const want: Want = {
      bundleName: APP_BUNDLE_NAME,
      abilityName: 'EntryFormAbility',
      parameters: {
        'ohos.extra.param.key.module_name': 'entry',
        'ohos.extra.param.key.form_name': formName,
        'ohos.extra.param.key.form_dimension': dimension
      }
    };
    try {
      formProvider.openFormManager(want);
    } catch (_e) {
      this.toast('请在系统桌面双指捏合 → 服务卡片，或在负一屏右上角「更多」添加「同济绳网」卡片');
    }
  }

  @Builder
  previewItemRow(c: WidgetCourseItem) {
    Row({ space: 8 }) {
      Column()
        .width(3)
        .height(26)
        .borderRadius(2)
        .backgroundColor(c.color)
      Column({ space: 1 }) {
        Text(c.name)
          .fontSize(12.5)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(`${c.timeRange} · ${c.location || '地点待定'}`)
          .fontSize(10.5)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 8, right: 8, top: 6, bottom: 6 })
    .borderRadius(10)
    .backgroundColor($r('app.color.inner_bg'))
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 14 }) {
          // 规格选择
          Column({ space: 10 }) {
            SectionTitleBar({ title: '今明课程服务卡片预览', badge: this.payload.weekLabel })
            SegmentedPill({
              options: ['2×2 紧凑', '2×4 横幅', '4×4 负一屏双栏'],
              selectedIndex: this.dimIdx,
              onSelect: (idx: number) => {
                this.dimIdx = idx;
                this.reloadPreview();
              }
            })

            // 模拟卡片实时预览
            Column({ space: 8 }) {
              Row({ space: 6 }) {
                Text(this.payload.title)
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                Text(this.payload.weekLabel)
                  .fontSize(10)
                  .fontColor($r('app.color.accent'))
                  .backgroundColor($r('app.color.accent_soft'))
                  .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                  .borderRadius(999)
                Blank()
                if (this.dimIdx !== 2) {
                  Row({ space: 4 }) {
                    Text(`今日(${this.payload.todayCount})`)
                      .fontSize(10.5)
                      .fontColor(this.previewTab === 0 ? Color.White : $r('app.color.text_secondary'))
                      .backgroundColor(this.previewTab === 0 ? $r('app.color.accent') : $r('app.color.inner_bg'))
                      .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                      .borderRadius(8)
                      .onClick(() => {
                        this.previewTab = 0;
                        this.reloadPreview();
                      })
                    Text(`明日(${this.payload.tomorrowCount})`)
                      .fontSize(10.5)
                      .fontColor(this.previewTab === 1 ? Color.White : $r('app.color.text_secondary'))
                      .backgroundColor(this.previewTab === 1 ? $r('app.color.accent') : $r('app.color.inner_bg'))
                      .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                      .borderRadius(8)
                      .onClick(() => {
                        this.previewTab = 1;
                        this.reloadPreview();
                      })
                  }
                }
              }
              .width('100%')

              Text(this.payload.nextHint)
                .fontSize(11)
                .fontColor($r('app.color.accent'))
                .width('100%')
                .padding({ left: 8, right: 8, top: 5, bottom: 5 })
                .borderRadius(8)
                .backgroundColor($r('app.color.accent_soft'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              if (this.dimIdx === 2) {
                // 4x4 双栏同屏预览
                Row({ space: 8 }) {
                  Column({ space: 6 }) {
                    Text(`${this.payload.todayShortLabel} (${this.payload.todayCount}节)`)
                      .fontSize(11)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.success'))
                      .width('100%')
                    if (this.payload.todayCourse.length === 0) {
                      Text('今日无课')
                        .fontSize(11.5)
                        .fontColor($r('app.color.text_secondary'))
                        .padding({ top: 18, bottom: 18 })
                    } else {
                      ForEach(this.payload.todayCourse.slice(0, 4), (c: WidgetCourseItem, idx: number) => {
                        this.previewItemRow(c)
                      }, (c: WidgetCourseItem, idx: number) => `pt_${idx}_${c.name}`)
                    }
                  }
                  .layoutWeight(1)

                  Column({ space: 6 }) {
                    Text(`${this.payload.tomorrowShortLabel} (${this.payload.tomorrowCount}节)`)
                      .fontSize(11)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.accent'))
                      .width('100%')
                    if (this.payload.tomorrowCourse.length === 0) {
                      Text('明日无课')
                        .fontSize(11.5)
                        .fontColor($r('app.color.text_secondary'))
                        .padding({ top: 18, bottom: 18 })
                    } else {
                      ForEach(this.payload.tomorrowCourse.slice(0, 4), (c: WidgetCourseItem, idx: number) => {
                        this.previewItemRow(c)
                      }, (c: WidgetCourseItem, idx: number) => `pm_${idx}_${c.name}`)
                    }
                  }
                  .layoutWeight(1)
                }
                .width('100%')
                .alignItems(VerticalAlign.Top)
              } else {
                // 2x2 / 2x4 单栏预览
                if ((this.previewTab === 0 ? this.payload.todayCourse : this.payload.tomorrowCourse).length === 0) {
                  Text(this.previewTab === 0 ? '今日无课，好好休息一下吧~' : '明日无课，可自由安排时间')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .width('100%')
                    .textAlign(TextAlign.Center)
                    .padding({ top: 16, bottom: 16 })
                } else {
                  ForEach(
                    (this.previewTab === 0 ? this.payload.todayCourse : this.payload.tomorrowCourse).slice(0, 3),
                    (c: WidgetCourseItem, idx: number) => {
                      this.previewItemRow(c)
                    },
                    (c: WidgetCourseItem, idx: number) => `ps_${this.previewTab}_${idx}_${c.name}`
                  )
                }
              }
            }
            .width('100%')
            .padding(14)
            .borderRadius(18)
            .backgroundColor($r('app.color.page_bg'))
            .border({ width: 0.8, color: $r('app.color.card_border') })
          }
          .width('100%')
          .padding(16)
          .borderRadius(20)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 0.7, color: $r('app.color.card_border') })

          // 一键添加与强制同步
          Column({ space: 10 }) {
            SectionTitleBar({ title: '添加到桌面与负一屏', badge: 'HarmonyOS FormKit' })

            Button('打开系统卡片管理器（课表卡片）')
              .width('100%')
              .height(44)
              .fontColor(Color.White)
              .backgroundColor($r('app.color.accent'))
              .onClick(() => {
                this.openSystemFormManager(FORM_NAME_SCHEDULE, DIM_VALUES[this.dimIdx]);
              })

            Row({ space: 10 }) {
              Button('添加考试卡片')
                .layoutWeight(1)
                .height(40)
                .fontSize(13)
                .fontColor($r('app.color.accent'))
                .backgroundColor($r('app.color.accent_soft'))
                .onClick(() => {
                  this.openSystemFormManager(FORM_NAME_EXAM, formInfo.FormDimension.Dimension_2_4);
                })
              Button('添加待办卡片')
                .layoutWeight(1)
                .height(40)
                .fontSize(13)
                .fontColor($r('app.color.accent'))
                .backgroundColor($r('app.color.accent_soft'))
                .onClick(() => {
                  this.openSystemFormManager(FORM_NAME_TODO, formInfo.FormDimension.Dimension_2_4);
                })
            }
            .width('100%')

            Button('立即同步全部已添加卡片')
              .width('100%')
              .height(42)
              .fontColor($r('app.color.text_primary'))
              .backgroundColor($r('app.color.inner_bg'))
              .border({ width: 0.7, color: $r('app.color.card_border') })
              .onClick(async () => {
                this.reloadPreview();
                await pushWidgetsUpdate();
                this.toast('已向系统桌面与负一屏推送最新卡片数据');
              })

            Text('提示：若在华为手机「负一屏（智慧助手·今天）」使用，建议添加 4×4 规格，可同屏显示今日与明日全部课程，深色模式下自动适配深蓝磨砂卡片底色。')
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .lineHeight(18)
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
    }
    .title('服务卡片与负一屏')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
