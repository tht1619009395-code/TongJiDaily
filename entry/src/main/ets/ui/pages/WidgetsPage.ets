import { Want } from '@kit.AbilityKit';
import { formInfo, formProvider } from '@kit.FormKit';
import { APP_BUNDLE_NAME } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import {
  buildExamWidgetPayload,
  buildScheduleWidgetPayload,
  buildTodoWidgetPayload,
  ExamWidgetPayload,
  FORM_NAME_EXAM,
  FORM_NAME_SCHEDULE,
  FORM_NAME_TODO,
  pushWidgetsUpdate,
  ScheduleWidgetPayload,
  TodoWidgetPayload,
  WidgetCourseItem,
  WidgetExamItem,
  WidgetTodoItem
} from '../../core/system/FormBridge';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { ImmersiveTopBar, SectionTitleBar, SegmentedPill } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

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
  @Local cardKindIdx: number = 0; // 0=今明课程, 1=考试倒计时, 2=待办与作业
  @Local dimIdx: number = 2; // 默认 4x4 负一屏双栏
  @Local previewTab: number = 0; // 0=今日, 1=明日
  @Local schedPayload: ScheduleWidgetPayload = buildScheduleWidgetPayload(formInfo.FormDimension.Dimension_4_4, 0);
  @Local examPayload: ExamWidgetPayload = buildExamWidgetPayload();
  @Local todoPayload: TodoWidgetPayload = buildTodoWidgetPayload();

  aboutToAppear(): void {
    this.reloadAllPreviews();
  }

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2200 });
    } catch (_e) { /* ignore */ }
  }

  private reloadAllPreviews(): void {
    this.schedPayload = buildScheduleWidgetPayload(DIM_VALUES[this.dimIdx], this.previewTab);
    this.examPayload = buildExamWidgetPayload();
    this.todoPayload = buildTodoWidgetPayload();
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
      Stack({ alignContent: Alignment.Top }) {
        AtmosphereBackdrop()

        Column() {
          ImmersiveTopBar({
            title: '服务卡片与负一屏',
            onBack: () => { this.pathStack.pop(); }
          })

          Scroll() {
          Column({ space: 14 }) {
            // 卡片类型切换
            SegmentedPill({
              options: ['今明课程卡', '考试倒计时', '待办与作业'],
              selectedIndex: this.cardKindIdx,
              onSelect: (idx: number) => {
                this.cardKindIdx = idx;
                this.reloadAllPreviews();
              }
            })

            // 实时预览区
            LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
              Column({ space: 10 }) {
                if (this.cardKindIdx === 0) {
                  SectionTitleBar({ title: '今明课程卡片实时预览', badge: this.schedPayload.weekLabel, symbol: $r('sys.symbol.calendar') })
                  SegmentedPill({
                    options: ['2×2 紧凑', '2×4 横幅', '4×4 负一屏双栏'],
                    selectedIndex: this.dimIdx,
                    onSelect: (idx: number) => {
                      this.dimIdx = idx;
                      this.reloadAllPreviews();
                    }
                  })

                  Column({ space: 8 }) {
                    Row({ space: 6 }) {
                      Text(this.schedPayload.title)
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.text_primary'))
                      Text(this.schedPayload.weekLabel)
                        .fontSize(10)
                        .fontColor($r('app.color.accent'))
                        .backgroundColor($r('app.color.accent_soft'))
                        .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                        .borderRadius(999)
                      Blank()
                      if (this.dimIdx !== 2) {
                        Row({ space: 4 }) {
                          Text(`今日(${this.schedPayload.todayCount})`)
                            .fontSize(10.5)
                            .fontColor(this.previewTab === 0 ? Color.White : $r('app.color.text_secondary'))
                            .backgroundColor(this.previewTab === 0 ? $r('app.color.accent') : $r('app.color.inner_bg'))
                            .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                            .borderRadius(8)
                            .onClick(() => {
                              this.previewTab = 0;
                              this.reloadAllPreviews();
                            })
                          Text(`明日(${this.schedPayload.tomorrowCount})`)
                            .fontSize(10.5)
                            .fontColor(this.previewTab === 1 ? Color.White : $r('app.color.text_secondary'))
                            .backgroundColor(this.previewTab === 1 ? $r('app.color.accent') : $r('app.color.inner_bg'))
                            .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                            .borderRadius(8)
                            .onClick(() => {
                              this.previewTab = 1;
                              this.reloadAllPreviews();
                            })
                        }
                      }
                    }
                    .width('100%')

                    Text(this.schedPayload.nextHint)
                      .fontSize(11)
                      .fontColor($r('app.color.accent'))
                      .width('100%')
                      .padding({ left: 8, right: 8, top: 5, bottom: 5 })
                      .borderRadius(8)
                      .backgroundColor($r('app.color.accent_soft'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })

                    if (this.dimIdx === 2) {
                      Row({ space: 8 }) {
                        Column({ space: 6 }) {
                          Text(`${this.schedPayload.todayShortLabel} (${this.schedPayload.todayCount}节)`)
                            .fontSize(11)
                            .fontWeight(FontWeight.Bold)
                            .fontColor($r('app.color.success'))
                            .width('100%')
                          if (this.schedPayload.todayCourse.length === 0) {
                            Text('今日无课')
                              .fontSize(11.5)
                              .fontColor($r('app.color.text_secondary'))
                              .padding({ top: 18, bottom: 18 })
                          } else {
                            ForEach(this.schedPayload.todayCourse.slice(0, 4), (c: WidgetCourseItem, idx: number) => {
                              this.previewItemRow(c)
                            }, (c: WidgetCourseItem, idx: number) => `pt_${idx}_${c.name}`)
                          }
                        }
                        .layoutWeight(1)

                        Column({ space: 6 }) {
                          Text(`${this.schedPayload.tomorrowShortLabel} (${this.schedPayload.tomorrowCount}节)`)
                            .fontSize(11)
                            .fontWeight(FontWeight.Bold)
                            .fontColor($r('app.color.accent'))
                            .width('100%')
                          if (this.schedPayload.tomorrowCourse.length === 0) {
                            Text('明日无课')
                              .fontSize(11.5)
                              .fontColor($r('app.color.text_secondary'))
                              .padding({ top: 18, bottom: 18 })
                          } else {
                            ForEach(this.schedPayload.tomorrowCourse.slice(0, 4), (c: WidgetCourseItem, idx: number) => {
                              this.previewItemRow(c)
                            }, (c: WidgetCourseItem, idx: number) => `pm_${idx}_${c.name}`)
                          }
                        }
                        .layoutWeight(1)
                      }
                      .width('100%')
                      .alignItems(VerticalAlign.Top)
                    } else {
                      if ((this.previewTab === 0 ? this.schedPayload.todayCourse : this.schedPayload.tomorrowCourse).length === 0) {
                        Text(this.previewTab === 0 ? '今日无课，好好休息一下吧~' : '明日无课，可自由安排时间')
                          .fontSize(12)
                          .fontColor($r('app.color.text_secondary'))
                          .width('100%')
                          .textAlign(TextAlign.Center)
                          .padding({ top: 16, bottom: 16 })
                      } else {
                        ForEach(
                          (this.previewTab === 0 ? this.schedPayload.todayCourse : this.schedPayload.tomorrowCourse).slice(0, 3),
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
                  .backgroundColor($r('app.color.card_bg'))
                  .border({ width: 0.8, color: $r('app.color.card_border') })
                } else if (this.cardKindIdx === 1) {
                  SectionTitleBar({ title: '考试卡片预览 (2×4)', badge: `${this.examPayload.count} 场`, symbol: $r('sys.symbol.clock') })
                  Column({ space: 6 }) {
                    if (this.examPayload.items.length === 0) {
                      Text('近期暂无考试，添加后自动同步至桌面卡片')
                        .fontSize(12)
                        .fontColor($r('app.color.text_secondary'))
                        .padding({ top: 20, bottom: 20 })
                        .width('100%')
                        .textAlign(TextAlign.Center)
                    } else {
                      ForEach(this.examPayload.items.slice(0, 3), (item: WidgetExamItem, idx: number) => {
                        Row({ space: 8 }) {
                          Column({ space: 2 }) {
                            Text(item.subject).fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
                            Text(`${item.timeText} · ${item.location}`).fontSize(10.5).fontColor($r('app.color.text_secondary'))
                          }
                          .layoutWeight(1)
                          .alignItems(HorizontalAlign.Start)
                          Text(item.countdown)
                            .fontSize(11)
                            .fontWeight(FontWeight.Bold)
                            .fontColor(item.urgent ? $r('app.color.danger') : $r('app.color.accent'))
                            .backgroundColor(item.urgent ? $r('app.color.danger_soft') : $r('app.color.accent_soft'))
                            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                            .borderRadius(8)
                        }
                        .width('100%')
                        .padding(9)
                        .borderRadius(11)
                        .backgroundColor($r('app.color.inner_bg'))
                      }, (item: WidgetExamItem, idx: number) => `pex_${idx}_${item.subject}`)
                    }
                  }
                  .width('100%')
                  .padding(14)
                  .borderRadius(18)
                  .backgroundColor($r('app.color.card_bg'))
                  .border({ width: 0.8, color: $r('app.color.card_border') })
                } else {
                  SectionTitleBar({ title: '待办卡片预览 (2×4)', badge: `${this.todoPayload.count} 项`, symbol: $r('sys.symbol.list_bullet') })
                  Column({ space: 6 }) {
                    if (this.todoPayload.items.length === 0) {
                      Text('所有待办均已完成，桌面卡片将展示「今日无事一身轻」')
                        .fontSize(12)
                        .fontColor($r('app.color.text_secondary'))
                        .padding({ top: 20, bottom: 20 })
                        .width('100%')
                        .textAlign(TextAlign.Center)
                    } else {
                      ForEach(this.todoPayload.items.slice(0, 3), (item: WidgetTodoItem, idx: number) => {
                        Row({ space: 8 }) {
                          Column().width(6).height(6).borderRadius(3).backgroundColor(item.overdue ? $r('app.color.danger') : $r('app.color.accent'))
                          Column({ space: 2 }) {
                            Text(item.title).fontSize(13).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
                            Text(item.subText).fontSize(10.5).fontColor($r('app.color.text_secondary'))
                          }
                          .layoutWeight(1)
                          .alignItems(HorizontalAlign.Start)
                        }
                        .width('100%')
                        .padding(9)
                        .borderRadius(11)
                        .backgroundColor($r('app.color.inner_bg'))
                      }, (item: WidgetTodoItem, idx: number) => `ptd_${idx}_${item.title}`)
                    }
                  }
                  .width('100%')
                  .padding(14)
                  .borderRadius(18)
                  .backgroundColor($r('app.color.card_bg'))
                  .border({ width: 0.8, color: $r('app.color.card_border') })
                }
              }
              .width('100%')
            }

            // 一键添加与强制同步
            LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
              Column({ space: 10 }) {
                SectionTitleBar({ title: '添加到桌面与负一屏', badge: 'HarmonyOS FormKit', symbol: $r('sys.symbol.plus') })

                Button() {
                  Row({ space: 8 }) {
                    SymbolGlyph($r('sys.symbol.calendar')).fontSize(18).fontColor([Color.White])
                    Text('打开系统卡片管理器（今明课程卡）')
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                  }
                }
                .width('100%')
                .height(46)
                .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
                .borderRadius(14)
                .onClick(() => {
                  this.openSystemFormManager(FORM_NAME_SCHEDULE, DIM_VALUES[this.dimIdx]);
                })

                Row({ space: 10 }) {
                  Button() {
                    Row({ space: 6 }) {
                      SymbolGlyph($r('sys.symbol.clock')).fontSize(16).fontColor([$r('app.color.accent')])
                      Text('添加考试卡片').fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.accent'))
                    }
                  }
                  .layoutWeight(1)
                  .height(42)
                  .backgroundColor($r('app.color.accent_soft'))
                  .borderRadius(13)
                  .onClick(() => {
                    this.openSystemFormManager(FORM_NAME_EXAM, formInfo.FormDimension.Dimension_2_4);
                  })

                  Button() {
                    Row({ space: 6 }) {
                      SymbolGlyph($r('sys.symbol.list_bullet')).fontSize(16).fontColor([$r('app.color.accent')])
                      Text('添加待办卡片').fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.accent'))
                    }
                  }
                  .layoutWeight(1)
                  .height(42)
                  .backgroundColor($r('app.color.accent_soft'))
                  .borderRadius(13)
                  .onClick(() => {
                    this.openSystemFormManager(FORM_NAME_TODO, formInfo.FormDimension.Dimension_2_4);
                  })
                }
                .width('100%')

                Button() {
                  Row({ space: 6 }) {
                    SymbolGlyph($r('sys.symbol.arrow_clockwise')).fontSize(15).fontColor([$r('app.color.text_primary')])
                    Text('立即同步全部已添加卡片').fontSize(13.5).fontColor($r('app.color.text_primary'))
                  }
                }
                .width('100%')
                .height(42)
                .backgroundColor(AppState.isDark ? '#2B1A263C' : '#94FFFFFF')
                .borderRadius(13)
                .onClick(async () => {
                  this.reloadAllPreviews();
                  await pushWidgetsUpdate();
                  this.toast('已向系统桌面与负一屏推送最新卡片数据');
                })

                Text('提示：华为手机负一屏（智慧助手·今天）推荐添加 4×4 规格，可同屏左右分栏显示今日与明日课程，深色模式下自动适配深蓝磨砂卡片底色。')
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .lineHeight(18)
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
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
