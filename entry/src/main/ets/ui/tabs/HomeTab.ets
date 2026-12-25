import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { CanvasSignNavParam, CourseRecord, ExamRecord, TodoRecord } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import { validateCanvasQrUrl } from '../../core/canvas/CanvasClient';
import {
  BellSlot,
  clampPeriod,
  computeWeekIndex,
  formatPeriodsLabel,
  formatPeriodsRange,
  getBellSlot,
  TONGJI_BELL_SLOTS,
  WEEKDAY_NAMES
} from '../../core/tongji/TongjiCalendar';
import { normalizeHexColor } from '../../core/system/FormBridge';
import { resolveAvatarSource } from '../../core/system/AvatarManager';
import { MascotEmptyView, SectionTitleBar, SheetHeaderBar } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

const DAY_MS: number = 24 * 60 * 60 * 1000;

@ComponentV2
export struct HomeTab {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local showBellSheet: boolean = false;
  @Local showCardsSheet: boolean = false;

  private greeting(): string {
    const h = new Date(AppState.tickStamp).getHours();
    if (h < 6) {
      return '辛苦啦';
    }
    if (h < 11) {
      return '早上好';
    }
    if (h < 14) {
      return '中午好';
    }
    if (h < 18) {
      return '下午好';
    }
    return '晚上好';
  }

  private dateLabel(offsetDays: number): string {
    const d = new Date(AppState.tickStamp + offsetDays * DAY_MS);
    return `${d.getMonth() + 1}月${d.getDate()}日 ${WEEKDAY_NAMES[d.getDay()]}`;
  }

  private coursesForOffset(offsetDays: number): CourseRecord[] {
    const base = new Date(AppState.tickStamp);
    const midnight = new Date(base.getFullYear(), base.getMonth(), base.getDate(), 0, 0, 0, 0).getTime() + offsetDays * DAY_MS;
    const d = new Date(midnight);
    const week = computeWeekIndex(midnight, AppState.semester.sundayBeginMs);
    if (week <= 0 || (AppState.semester.totalWeeks > 0 && week > AppState.semester.totalWeeks)) {
      return [];
    }
    return AppState.courses
      .filter((c: CourseRecord) => c.dayOfWeek === d.getDay() && c.weeks.includes(week))
      .sort((a: CourseRecord, b: CourseRecord) => (a.periods[0] ?? 1) - (b.periods[0] ?? 1));
  }

  private todayOffsetMs(): number {
    const now = new Date(AppState.tickStamp);
    return ((now.getHours() * 60 + now.getMinutes()) * 60 + now.getSeconds()) * 1000;
  }

  private courseStatusLabel(c: CourseRecord, list: CourseRecord[]): string {
    const offset = this.todayOffsetMs();
    const s = getBellSlot(clampPeriod(c.periods[0] ?? 1));
    const e = getBellSlot(clampPeriod(c.periods[c.periods.length - 1] ?? 1));
    if (offset > e.endMs) {
      return '已结束';
    }
    if (offset >= s.startMs && offset <= e.endMs) {
      return '上课中';
    }
    for (let i = 0; i < list.length; i++) {
      const it = list[i];
      const itS = getBellSlot(clampPeriod(it.periods[0] ?? 1));
      if (offset < itS.startMs) {
        return it.id === c.id ? '下节' : '';
      }
    }
    return '';
  }

  private async quickCanvasScan(): Promise<void> {
    const selected = AppState.canvasAccounts.filter(a => a.selected);
    if (selected.length === 0) {
      this.pathStack.pushPath({ name: 'CanvasAccounts' });
      return;
    }
    const ctx = AppState.getHostContext();
    if (ctx === null) {
      return;
    }
    const opts: scanBarcode.ScanOptions = {
      scanTypes: [scanCore.ScanType.QR_CODE, scanCore.ScanType.AZTEC_CODE, scanCore.ScanType.DATAMATRIX_CODE],
      enableMultiMode: false,
      enableAlbum: true
    };
    try {
      const res = await scanBarcode.startScanForResult(ctx as common.UIAbilityContext, opts);
      const raw = (res.originalValue ?? '').trim();
      if (raw === '') {
        return;
      }
      const check = validateCanvasQrUrl(raw);
      if (!check.valid) {
        this.getUIContext().getPromptAction().showToast({ message: check.errorMessage });
        return;
      }
      const param: CanvasSignNavParam = { qrUrl: check.normalizedUrl };
      this.pathStack.pushPath({ name: 'CanvasSign', param: param });
    } catch (e) {
      const err = e as BusinessError;
      if (err.code !== 1000500002) {
        this.getUIContext().getPromptAction().showToast({ message: `扫码未完成：${err.message || err.code}` });
      }
    }
  }

  @Builder
  quickHubItem(icon: Resource, label: string, routeName: string) {
    Column() {
      LiquidGlassCard({
        cardRadius: 18,
        cardPadding: { top: 11, bottom: 11, left: 4, right: 4 },
        variant: 'thin',
        interactive: true,
        onCardClick: () => {
          this.pathStack.pushPath({ name: routeName });
        }
      }) {
        Column({ space: 6 }) {
          Column() {
            Image(icon)
              .width(22)
              .height(22)
              .objectFit(ImageFit.Contain)
          }
          .width(38)
          .height(38)
          .borderRadius(12)
          .backgroundColor(AppState.isDark ? '#20324E' : '#B8E8F1FC')
          .justifyContent(FlexAlign.Center)

          Text(label)
            .fontSize(11.5)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
      }
    }
    .layoutWeight(1)
  }

  @Builder
  courseItemCard(c: CourseRecord, statusText: string) {
    Row({ space: 10 }) {
      Column()
        .width(3.5)
        .height(32)
        .borderRadius(2)
        .backgroundColor(normalizeHexColor(c.colorHex))
        .opacity(statusText === '已结束' ? 0.4 : 1)

      Column({ space: 2 }) {
        Row({ space: 6 }) {
          Text(c.name)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(statusText === '已结束' ? $r('app.color.text_secondary') : $r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          if (statusText !== '') {
            Text(statusText)
              .fontSize(10)
              .fontWeight(FontWeight.Bold)
              .fontColor(statusText === '已结束' ? $r('app.color.text_secondary') : Color.White)
              .backgroundColor(
                statusText === '上课中'
                  ? $r('app.color.success')
                  : (statusText === '下节' ? $r('app.color.accent') : $r('app.color.card_border'))
              )
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(6)
          }
        }
        .width('100%')

        Text(`${formatPeriodsRange(c.periods)} · ${c.location || '地点待定'}`)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Text(formatPeriodsLabel(c.periods))
        .fontSize(11)
        .fontWeight(FontWeight.Medium)
        .fontColor(statusText === '已结束' ? $r('app.color.text_secondary') : $r('app.color.accent'))
        .backgroundColor($r('app.color.accent_soft'))
        .padding({ left: 7, right: 7, top: 3, bottom: 3 })
        .borderRadius(8)
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 9, bottom: 9 })
    .borderRadius(13)
    .backgroundColor(AppState.isDark ? '#CC142034' : '#94FFFFFF')
    .border({ width: 0.6, color: AppState.isDark ? '#26344C' : '#C2FFFFFF' })
  }

  @Builder
  bellScheduleSheet() {
    Column({ space: 8 }) {
      SheetHeaderBar({
        title: '同济大学 11 节次作息时间表',
        onClose: () => { this.showBellSheet = false; }
      })
      Text(AppState.calendar.detailLabel)
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
        .margin({ bottom: 4 })

      Scroll() {
        Column({ space: 6 }) {
          ForEach(TONGJI_BELL_SLOTS, (slot: BellSlot) => {
            Row() {
              Text(`${slot.section} · 第 ${slot.period} 节`)
                .fontSize(13.5)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              Text(`${slot.start} - ${slot.end}`)
                .fontSize(13.5)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.accent'))
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .borderRadius(12)
            .backgroundColor($r('app.color.inner_bg'))
          }, (slot: BellSlot) => `bell_${slot.period}`)
        }
        .padding({ bottom: 20 })
      }
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 12 })
  }

  @Builder
  homeCardsSheet() {
    Column({ space: 10 }) {
      SheetHeaderBar({
        title: '首页显示卡片',
        onClose: () => { this.showCardsSheet = false; }
      })

      this.cardSwitchRow('Canvas 课堂签到', AppState.settings.showCanvasCard, (v: boolean) => {
        AppState.updateSettings({ showCanvasCard: v });
      })
      this.cardSwitchRow('今明两日课程', AppState.settings.showScheduleCard, (v: boolean) => {
        AppState.updateSettings({ showScheduleCard: v });
      })
      this.cardSwitchRow('考试倒计时', AppState.settings.showExamCard, (v: boolean) => {
        AppState.updateSettings({ showExamCard: v });
      })
      this.cardSwitchRow('待办与作业', AppState.settings.showTodoCard, (v: boolean) => {
        AppState.updateSettings({ showTodoCard: v });
      })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 28 })
  }

  @Builder
  cardSwitchRow(label: string, checked: boolean, onChange: (val: boolean) => void) {
    Row() {
      Text(label)
        .fontSize(15)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: checked })
        .selectedColor($r('app.color.accent'))
        .onChange((isOn: boolean) => onChange(isOn))
    }
    .width('100%')
    .padding({ left: 14, right: 12, top: 8, bottom: 8 })
    .borderRadius(12)
    .backgroundColor($r('app.color.inner_bg'))
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        // 1. 顶部头像、问候与校历
        Row({ space: 10 }) {
          Image(resolveAvatarSource(AppState.settings.avatarUri))
            .width(42)
            .height(42)
            .borderRadius(21)
            .objectFit(ImageFit.Cover)
            .border({ width: 1.2, color: AppState.isDark ? '#4560A5FA' : '#CCFFFFFF' })
            .shadow({ radius: 10, color: AppState.isDark ? '#40000000' : '#180B4EA2', offsetY: 3 })

          Column({ space: 4 }) {
            Text(`${this.greeting()}，${AppState.settings.nickname || '同济人'}`)
              .fontSize(21)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Row({ space: 8 }) {
              Text(AppState.calendar.shortLabel)
                .fontSize(11.5)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.accent'))
                .backgroundColor($r('app.color.accent_soft'))
                .padding({ left: 9, right: 9, top: 3, bottom: 3 })
                .borderRadius(999)

              Text(this.dateLabel(0))
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Row({ space: 8 }) {
            Button('作息')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent'))
              .backgroundColor($r('app.color.card_bg'))
              .border({ width: 0.7, color: $r('app.color.card_border') })
              .height(34)
              .onClick(() => { this.showBellSheet = true; })
              .bindSheet($$this.showBellSheet, this.bellScheduleSheet(), {
                height: SheetSize.LARGE,
                dragBar: true,
                showClose: false,
                backgroundColor: $r('app.color.card_bg')
              })

            Button('卡片')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .backgroundColor($r('app.color.card_bg'))
              .border({ width: 0.7, color: $r('app.color.card_border') })
              .height(34)
              .onClick(() => { this.showCardsSheet = true; })
              .bindSheet($$this.showCardsSheet, this.homeCardsSheet(), {
                height: SheetSize.FIT_CONTENT,
                dragBar: true,
                showClose: false,
                backgroundColor: $r('app.color.card_bg')
              })
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        // 2. 四格快捷入口
        Row({ space: 10 }) {
          this.quickHubItem($r('app.media.tj_schedule'), '本地课表', 'Schedule')
          this.quickHubItem($r('app.media.tj_gpa'), '绩点测算', 'Gpa')
          this.quickHubItem($r('app.media.tj_bus'), '嘉定班车', 'Bus')
          this.quickHubItem($r('app.media.tj_focus'), '专注自习', 'Focus')
        }
        .width('100%')

        // 3. Canvas 签到卡片
        if (AppState.settings.showCanvasCard) {
          LiquidGlassCard({
            cardRadius: 22,
            cardPadding: 16,
            interactive: true,
            onCardClick: () => {
              this.pathStack.pushPath({ name: 'CanvasAccounts' });
            }
          }) {
            Column({ space: 10 }) {
              SectionTitleBar({
                title: 'Canvas 课堂签到',
                badge: AppState.canvasAccounts.length === 0
                  ? '待配置'
                  : `${AppState.canvasAccounts.filter(a => a.selected).length}/${AppState.canvasAccounts.length} 已选`,
                showArrow: true
              })
              Text(
                AppState.canvasAccounts.length === 0
                  ? '支持粘贴导入 BatchTJ JSON，硬件安全库本地加密保存令牌'
                  : '无状态独立会话并发防串号，点「直接扫码」一键完成点名'
              )
                .fontSize(12.5)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')

              Row({ space: 10 }) {
                Button('账号与分组')
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.accent'))
                  .backgroundColor(AppState.isDark ? '#1E3254' : '#BFE8F1FC')
                  .height(40)
                  .layoutWeight(1)
                  .onClick(() => {
                    this.pathStack.pushPath({ name: 'CanvasAccounts' });
                  })

                Button(`直接扫码 (${AppState.canvasAccounts.filter(a => a.selected).length})`)
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
                  .height(40)
                  .layoutWeight(1)
                  .onClick(() => {
                    this.quickCanvasScan();
                  })
              }
              .width('100%')
            }
            .width('100%')
          }
        }

        // 4. 今明课程卡片
        if (AppState.settings.showScheduleCard) {
          LiquidGlassCard({
            cardRadius: 22,
            cardPadding: 16,
            interactive: true,
            onCardClick: () => {
              this.pathStack.pushPath({ name: 'Schedule' });
            }
          }) {
            Column({ space: 8 }) {
              SectionTitleBar({
                title: '今明课程',
                badge: `今 ${this.coursesForOffset(0).length} · 明 ${this.coursesForOffset(1).length}`,
                showArrow: true
              })

              if (this.coursesForOffset(0).length === 0 && this.coursesForOffset(1).length === 0) {
                MascotEmptyView({
                  message: AppState.calendar.inSemester
                    ? '今明两天都没有课哦~ 享受草莓蛋糕吧！'
                    : AppState.calendar.detailLabel
                })
              } else {
                // 今日
                Row({ space: 6 }) {
                  Column().width(7).height(7).borderRadius(4).backgroundColor($r('app.color.success'))
                  Text(`今日 · ${this.dateLabel(0)}`)
                    .fontSize(12.5)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.success'))
                    .layoutWeight(1)
                  Text(`${this.coursesForOffset(0).length} 节`)
                    .fontSize(11)
                    .fontColor($r('app.color.text_secondary'))
                }
                .width('100%')

                if (this.coursesForOffset(0).length === 0) {
                  Text('今日无课，好好休息一下吧~')
                    .fontSize(12.5)
                    .fontColor($r('app.color.text_secondary'))
                    .width('100%')
                    .padding(10)
                    .borderRadius(12)
                    .backgroundColor(AppState.isDark ? '#CC142034' : '#85FFFFFF')
                } else {
                  ForEach(this.coursesForOffset(0), (c: CourseRecord) => {
                    this.courseItemCard(c, this.courseStatusLabel(c, this.coursesForOffset(0)))
                  }, (c: CourseRecord) => `ht_${c.id}_${AppState.tickStamp}`)
                }

                // 明日
                Row({ space: 6 }) {
                  Column().width(7).height(7).borderRadius(4).backgroundColor($r('app.color.accent'))
                  Text(`明日 · ${this.dateLabel(1)}`)
                    .fontSize(12.5)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.accent'))
                    .layoutWeight(1)
                  Text(`${this.coursesForOffset(1).length} 节`)
                    .fontSize(11)
                    .fontColor($r('app.color.text_secondary'))
                }
                .width('100%')
                .margin({ top: 6 })

                if (this.coursesForOffset(1).length === 0) {
                  Text('明日无课，可自由安排时间')
                    .fontSize(12.5)
                    .fontColor($r('app.color.text_secondary'))
                    .width('100%')
                    .padding(10)
                    .borderRadius(12)
                    .backgroundColor(AppState.isDark ? '#CC142034' : '#85FFFFFF')
                } else {
                  ForEach(this.coursesForOffset(1), (c: CourseRecord) => {
                    this.courseItemCard(c, '')
                  }, (c: CourseRecord) => `hm_${c.id}`)
                }
              }
            }
            .width('100%')
          }
        }

        // 5. 考试信息卡片
        if (AppState.settings.showExamCard) {
          LiquidGlassCard({
            cardRadius: 22,
            cardPadding: 16,
            interactive: true,
            onCardClick: () => {
              this.pathStack.pushPath({ name: 'Exams' });
            }
          }) {
            Column({ space: 8 }) {
              SectionTitleBar({
                title: '考试信息',
                badge: AppState.exams.length > 0 ? `${AppState.exams.length} 场` : '',
                showArrow: true
              })
              if (AppState.exams.length === 0) {
                MascotEmptyView({ message: '锵锵 最近——没·考·试！' })
              } else {
                ForEach(AppState.exams.slice(0, 3), (ex: ExamRecord) => {
                  Row({ space: 10 }) {
                    Column({ space: 2 }) {
                      Text(ex.subject)
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.text_primary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(`${ex.timeText} · ${ex.location || '考场待定'}`)
                        .fontSize(12)
                        .fontColor($r('app.color.text_secondary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Text(ex.examType)
                      .fontSize(11)
                      .fontColor($r('app.color.accent'))
                      .backgroundColor($r('app.color.accent_soft'))
                      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                      .borderRadius(8)
                  }
                  .width('100%')
                  .padding(10)
                  .borderRadius(12)
                  .backgroundColor(AppState.isDark ? '#CC142034' : '#8CFFFFFF')
                }, (ex: ExamRecord) => `hex_${ex.id}`)
              }
            }
            .width('100%')
          }
        }

        // 6. 待办卡片
        if (AppState.settings.showTodoCard) {
          LiquidGlassCard({
            cardRadius: 22,
            cardPadding: 16,
            interactive: true,
            onCardClick: () => {
              this.pathStack.pushPath({ name: 'Todos' });
            }
          }) {
            Column({ space: 8 }) {
              SectionTitleBar({
                title: '待办与作业',
                badge: AppState.todos.filter(t => !t.completed).length > 0
                  ? `${AppState.todos.filter(t => !t.completed).length} 项待办`
                  : '',
                showArrow: true
              })
              if (AppState.todos.filter(t => !t.completed).length === 0) {
                MascotEmptyView({ message: '今日无事一身轻~' })
              } else {
                ForEach(AppState.todos.filter(t => !t.completed).slice(0, 4), (t: TodoRecord) => {
                  Row({ space: 10 }) {
                    Checkbox()
                      .select(t.completed)
                      .selectedColor($r('app.color.accent'))
                      .onChange(() => {
                        AppState.toggleTodo(t.id);
                      })
                    Column({ space: 2 }) {
                      Text(t.title)
                        .fontSize(14)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_primary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      if (t.dueText !== '' || t.courseName !== '') {
                        Text(`${t.courseName ? t.courseName + ' · ' : ''}${t.dueText ? '截止 ' + t.dueText : t.channel}`)
                          .fontSize(11.5)
                          .fontColor($r('app.color.text_secondary'))
                          .maxLines(1)
                      }
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)
                  }
                  .width('100%')
                  .padding({ left: 8, right: 10, top: 7, bottom: 7 })
                  .borderRadius(12)
                  .backgroundColor(AppState.isDark ? '#CC142034' : '#8CFFFFFF')
                }, (t: TodoRecord) => `htd_${t.id}_${t.completed}`)
              }
            }
            .width('100%')
          }
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: AppState.topInsetVp + 10, bottom: AppState.bottomInsetVp + 104 })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
