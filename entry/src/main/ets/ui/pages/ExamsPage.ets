import { common } from '@kit.AbilityKit';
import { ExamRecord, generateId, WebPageParam } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import { syncExamsToCalendar } from '../../core/system/CalendarSync';
import { parseTimeTextToRange } from '../../core/tongji/TongjiScheduleParser';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { GlassIconButton, ImmersiveTopBar, MascotEmptyView, SegmentedPill, SheetHeaderBar } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

const DAY_MS: number = 24 * 60 * 60 * 1000;

@Builder
export function ExamsPageBuilder() {
  ExamsPage()
}

@ComponentV2
export struct ExamsPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local filterIdx: number = 0; // 0=待考, 1=全部, 2=已结束
  @Local showSheet: boolean = false;
  @Local editingId: string = '';
  @Local editSubject: string = '';
  @Local editLocation: string = '';
  @Local editTimeText: string = '';
  @Local editType: string = '期末考试';

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2200 });
    } catch (_e) { /* ignore */ }
  }

  private upcomingExams(): ExamRecord[] {
    return AppState.exams.filter((ex: ExamRecord) => ex.endStampMs >= AppState.tickStamp);
  }

  private filteredExams(): ExamRecord[] {
    if (this.filterIdx === 0) {
      return this.upcomingExams();
    }
    if (this.filterIdx === 2) {
      return AppState.exams.filter((ex: ExamRecord) => ex.endStampMs < AppState.tickStamp);
    }
    return AppState.exams;
  }

  private countdownLabel(ex: ExamRecord): string {
    const now = AppState.tickStamp;
    if (now > ex.endStampMs) {
      return '已结束';
    }
    if (now >= ex.startStampMs) {
      return '进行中';
    }
    const diff = ex.startStampMs - now;
    const days = Math.floor(diff / DAY_MS);
    const hours = Math.floor((diff % DAY_MS) / 3600000);
    const mins = Math.floor((diff % 3600000) / 60000);
    if (days > 0) {
      return `剩 ${days}天${hours}时`;
    }
    return hours > 0 ? `剩 ${hours}时${mins}分` : `剩 ${mins} 分钟`;
  }

  private isUrgent(ex: ExamRecord): boolean {
    const diff = ex.startStampMs - AppState.tickStamp;
    return diff > 0 && diff < 3 * DAY_MS;
  }

  private openAdd(): void {
    const d = new Date(Date.now() + 7 * DAY_MS);
    const y = d.getFullYear();
    const mo = (d.getMonth() + 1).toString().padStart(2, '0');
    const da = d.getDate().toString().padStart(2, '0');
    this.editingId = '';
    this.editSubject = '';
    this.editLocation = '';
    this.editTimeText = `${y}-${mo}-${da} 09:00~11:00`;
    this.editType = '期末考试';
    this.showSheet = true;
  }

  private openEdit(ex: ExamRecord): void {
    this.editingId = ex.id;
    this.editSubject = ex.subject;
    this.editLocation = ex.location;
    this.editTimeText = ex.timeText;
    this.editType = ex.examType;
    this.showSheet = true;
  }

  @Builder
  examSheetBuilder() {
    Column({ space: 12 }) {
      SheetHeaderBar({
        title: this.editingId !== '' ? '编辑考试' : '新增考试',
        icon: $r('app.media.tj_exam'),
        onClose: () => { this.showSheet = false; }
      })

      TextInput({ text: this.editSubject, placeholder: '考试科目名称（必填）' })
        .onChange((v: string) => { this.editSubject = v; })
      TextInput({ text: this.editLocation, placeholder: '考场与座位号（如 博楼 302 15号）' })
        .onChange((v: string) => { this.editLocation = v; })
      TextInput({ text: this.editTimeText, placeholder: '格式：2026-06-20 09:00~11:00' })
        .onChange((v: string) => { this.editTimeText = v; })

      Row({ space: 6 }) {
        ForEach(['期末考试', '期中考试', '随堂测验', '四六级'], (tp: string) => {
          Text(tp)
            .fontSize(12)
            .fontColor(this.editType === tp ? Color.White : $r('app.color.text_primary'))
            .backgroundColor(this.editType === tp
              ? (AppState.isDark ? '#2563EB' : $r('app.color.accent'))
              : $r('app.color.inner_bg'))
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .borderRadius(999)
            .onClick(() => { this.editType = tp; })
        }, (tp: string) => `et_${tp}`)
      }
      .width('100%')

      Row({ space: 10 }) {
        if (this.editingId !== '') {
          Button('删除')
            .fontColor($r('app.color.danger'))
            .backgroundColor($r('app.color.danger_soft'))
            .layoutWeight(1)
            .onClick(() => {
              AppState.deleteExam(this.editingId);
              this.showSheet = false;
              this.toast('已删除考试');
            })
        }
        Button('保存')
          .fontColor(Color.White)
          .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
          .layoutWeight(1)
          .onClick(() => {
            if (this.editSubject.trim() === '') {
              this.toast('请填写考试科目');
              return;
            }
            const range = parseTimeTextToRange(this.editTimeText);
            AppState.upsertExam({
              id: this.editingId !== '' ? this.editingId : generateId('ex'),
              subject: this.editSubject.trim(),
              location: this.editLocation.trim(),
              timeText: this.editTimeText.trim(),
              examType: this.editType,
              startStampMs: range[0],
              endStampMs: range[1]
            });
            this.showSheet = false;
            this.toast('已保存考试安排');
          })
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 10, bottom: 28 })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        AtmosphereBackdrop()

        Column() {
          ImmersiveTopBar({
            title: '考试倒计时',
            rightSymbol: $r('sys.symbol.plus'),
            onBack: () => { this.pathStack.pop(); },
            onRightTap: () => { this.openAdd(); }
          })

          Scroll() {
          Column({ space: 13 }) {
            // 顶部总览英雄液态玻璃卡
            LiquidGlassCard({ cardRadius: 22, cardPadding: 18, variant: 'hero' }) {
              Column({ space: 10 }) {
                Row({ space: 10 }) {
                  Column() {
                    Image($r('app.media.tj_exam')).width(26).height(26)
                  }
                  .width(44)
                  .height(44)
                  .borderRadius(14)
                  .backgroundColor($r('app.color.card_bg'))
                  .justifyContent(FlexAlign.Center)

                  Column({ space: 2 }) {
                    Text(this.upcomingExams().length > 0
                      ? `下一场：${this.upcomingExams()[0].subject}`
                      : '近期暂无待考科目')
                      .fontSize(16)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(this.upcomingExams().length > 0
                      ? `${this.countdownLabel(this.upcomingExams()[0])} · ${this.upcomingExams()[0].location || '考场待定'}`
                      : '可从同济 1 系统在线导入，或点击下方手动添加')
                      .fontSize(12)
                      .fontColor('#E6FFFFFF')
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')

                Row({ space: 8 }) {
                  GlassIconButton({
                    symbol: $r('sys.symbol.plus'),
                    label: '添加考试',
                    tint: AppState.isDark ? Color.White : $r('app.color.accent'),
                    bgColor: AppState.isDark ? '#2563EB' : '#F2FFFFFF',
                    btnHeight: 36,
                    onTap: () => { this.openAdd(); }
                  })
                  GlassIconButton({
                    symbol: $r('sys.symbol.arrow_down_circle'),
                    label: '1系统导入',
                    tint: Color.White,
                    bgColor: AppState.isDark ? '#2E60A5FA' : '#33FFFFFF',
                    btnHeight: 36,
                    onTap: () => {
                      const p: WebPageParam = {
                        title: '1系统考试导入',
                        url: 'https://1.tongji.edu.cn',
                        extractMode: 'exam'
                      };
                      this.pathStack.pushPath({ name: 'CampusWeb', param: p });
                    }
                  })
                  GlassIconButton({
                    symbol: $r('sys.symbol.calendar'),
                    label: '写入日历',
                    tint: Color.White,
                    bgColor: AppState.isDark ? '#2E60A5FA' : '#33FFFFFF',
                    btnHeight: 36,
                    onTap: async () => {
                      const ctx = AppState.getHostContext();
                      if (ctx === null) {
                        return;
                      }
                      const n = await syncExamsToCalendar(ctx as common.UIAbilityContext, AppState.exams);
                      this.toast(n >= 0 ? `已写入 ${n} 条考试提醒到系统日历` : '请先授予日历权限');
                    }
                  })
                }
                .width('100%')
              }
              .width('100%')
            }

            // 筛选栏 + 清空
            Row({ space: 8 }) {
              Column() {
                SegmentedPill({
                  options: [
                    `待考 (${this.upcomingExams().length})`,
                    `全部 (${AppState.exams.length})`,
                    `已结束 (${AppState.exams.length - this.upcomingExams().length})`
                  ],
                  selectedIndex: this.filterIdx,
                  onSelect: (idx: number) => { this.filterIdx = idx; }
                })
              }
              .layoutWeight(1)

              if (AppState.exams.length > 0) {
                GlassIconButton({
                  symbol: $r('sys.symbol.trash'),
                  tint: $r('app.color.danger'),
                  bgColor: $r('app.color.danger_soft'),
                  btnHeight: 36,
                  onTap: () => {
                    AppState.clearExams();
                    this.toast('已清空全部考试记录');
                  }
                })
              }
            }
            .width('100%')

            if (this.filteredExams().length === 0) {
              LiquidGlassCard({ cardRadius: 22, cardPadding: 20 }) {
                MascotEmptyView({
                  message: this.filterIdx === 2 ? '还没有已结束的考试记录~' : '锵锵 最近——没·考·试！'
                })
              }
            } else {
              ForEach(this.filteredExams(), (ex: ExamRecord) => {
                LiquidGlassCard({
                  cardRadius: 18,
                  cardPadding: 14,
                  interactive: true,
                  onCardClick: () => { this.openEdit(ex); }
                }) {
                  Row({ space: 12 }) {
                    Column()
                      .width(4)
                      .height(48)
                      .borderRadius(2)
                      .backgroundColor(this.isUrgent(ex) ? $r('app.color.danger') : $r('app.color.accent'))

                    Column({ space: 4 }) {
                      Row({ space: 6 }) {
                        Text(ex.subject)
                          .fontSize(15.5)
                          .fontWeight(FontWeight.Bold)
                          .fontColor($r('app.color.text_primary'))
                          .layoutWeight(1)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                        Text(ex.examType)
                          .fontSize(10.5)
                          .fontColor($r('app.color.text_secondary'))
                          .backgroundColor(AppState.isDark ? '#2B1A263C' : '#99FFFFFF')
                          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                          .borderRadius(6)
                      }
                      .width('100%')

                      Row({ space: 5 }) {
                        SymbolGlyph($r('sys.symbol.clock')).fontSize(12).fontColor([$r('app.color.text_secondary')])
                        Text(ex.timeText)
                          .fontSize(12)
                          .fontColor($r('app.color.text_secondary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .layoutWeight(1)
                      }
                      .width('100%')

                      if (ex.location !== '') {
                        Row({ space: 5 }) {
                          SymbolGlyph($r('sys.symbol.pin')).fontSize(11.5).fontColor([$r('app.color.accent')])
                          Text(ex.location)
                            .fontSize(11.5)
                            .fontColor($r('app.color.text_secondary'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .layoutWeight(1)
                        }
                        .width('100%')
                      }
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Text(this.countdownLabel(ex))
                      .fontSize(11.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.isUrgent(ex) ? $r('app.color.danger') : $r('app.color.accent'))
                      .backgroundColor(this.isUrgent(ex) ? $r('app.color.danger_soft') : $r('app.color.accent_soft'))
                      .padding({ left: 9, right: 9, top: 5, bottom: 5 })
                      .borderRadius(10)
                  }
                  .width('100%')
                }
              }, (ex: ExamRecord) => `ex_${ex.id}_${ex.startStampMs}_${this.filterIdx}`)
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: AppState.bottomInsetVp + 28 })
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
        .bindSheet($$this.showSheet, this.examSheetBuilder(), {
          height: SheetSize.FIT_CONTENT,
          dragBar: true,
          showClose: false,
          backgroundColor: $r('app.color.card_bg')
        })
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
