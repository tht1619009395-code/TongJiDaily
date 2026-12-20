import {
  COURSE_COLOR_PALETTE,
  CourseRecord,
  generateId,
  WebPageParam
} from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import {
  BellSlot,
  buildCourseOverview,
  CourseOverviewGroup,
  CourseOverviewSlot,
  formatPeriodsLabel,
  formatPeriodsRange,
  formatWeekRanges,
  parseWeekExpression,
  TONGJI_BELL_SLOTS,
  WEEKDAY_NAMES
} from '../../core/tongji/TongjiCalendar';
import { normalizeHexColor } from '../../core/system/FormBridge';
import { MascotEmptyView } from '../components/CommonWidgets';

const DAY_MS: number = 24 * 60 * 60 * 1000;
const GRID_DAYS: number[] = [1, 2, 3, 4, 5, 6, 0];
const CELL_HEIGHT: number = 58;

interface WeekDayHeader {
  dayOfWeek: number;
  label: string;
  dateStr: string;
  isToday: boolean;
}

@Builder
export function SchedulePageBuilder() {
  SchedulePage()
}

@ComponentV2
export struct SchedulePage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local viewWeek: number = 1;
  @Local showEditorSheet: boolean = false;
  @Local showOverviewSheet: boolean = false;

  // 编辑态字段
  @Local editingId: string = '';
  @Local editName: string = '';
  @Local editTeacher: string = '';
  @Local editLocation: string = '';
  @Local editDay: number = 1;
  @Local editStartPeriod: number = 1;
  @Local editEndPeriod: number = 2;
  @Local editWeeksText: string = '1-16';
  @Local editColor: string = '#93C5FD';
  @Local editCredits: string = '';

  aboutToAppear(): void {
    const cur = AppState.calendar.currentWeek;
    this.viewWeek = cur > 0 ? cur : 1;
  }

  private toast(msg: string): void {
    this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
  }

  private getWeekHeaders(): WeekDayHeader[] {
    const base = new Date(AppState.semester.sundayBeginMs);
    const mondayBase = base.getDay() === 0
      ? base.getTime() + DAY_MS
      : base.getTime();
    const weekMon = mondayBase + (this.viewWeek - 1) * 7 * DAY_MS;
    const today = new Date(AppState.tickStamp);
    const ty = today.getFullYear();
    const tm = today.getMonth();
    const td = today.getDate();

    const out: WeekDayHeader[] = [];
    for (let i = 0; i < GRID_DAYS.length; i++) {
      const d = new Date(weekMon + i * DAY_MS);
      out.push({
        dayOfWeek: GRID_DAYS[i],
        label: WEEKDAY_NAMES[GRID_DAYS[i]],
        dateStr: `${d.getMonth() + 1}/${d.getDate()}`,
        isToday: d.getFullYear() === ty && d.getMonth() === tm && d.getDate() === td
      });
    }
    return out;
  }

  private getCoursesForDay(dayOfWeek: number): CourseRecord[] {
    return AppState.courses
      .filter((c: CourseRecord) => c.dayOfWeek === dayOfWeek && c.weeks.includes(this.viewWeek))
      .sort((a: CourseRecord, b: CourseRecord) => (a.periods[0] ?? 1) - (b.periods[0] ?? 1));
  }

  private openAddSheet(dayOfWeek: number, startPeriod: number): void {
    this.editingId = '';
    this.editName = '';
    this.editTeacher = '';
    this.editLocation = '';
    this.editDay = dayOfWeek;
    this.editStartPeriod = startPeriod;
    this.editEndPeriod = Math.min(11, startPeriod + 1);
    this.editWeeksText = '1-16';
    this.editColor = COURSE_COLOR_PALETTE[AppState.courses.length % COURSE_COLOR_PALETTE.length];
    this.editCredits = '';
    this.showEditorSheet = true;
  }

  private openEditSheet(c: CourseRecord): void {
    this.editingId = c.id;
    this.editName = c.name;
    this.editTeacher = c.teacher;
    this.editLocation = c.location;
    this.editDay = c.dayOfWeek;
    const sorted = c.periods.slice().sort((a, b) => a - b);
    this.editStartPeriod = sorted[0] ?? 1;
    this.editEndPeriod = sorted[sorted.length - 1] ?? this.editStartPeriod;
    this.editWeeksText = formatWeekRanges(c.weeks).replace(/第|周|\s+/g, '');
    this.editColor = normalizeHexColor(c.colorHex);
    this.editCredits = c.credits;
    this.showEditorSheet = true;
  }

  private saveEditingCourse(): void {
    const name = this.editName.trim();
    if (name === '') {
      this.toast('请填写课程名称');
      return;
    }
    const s = Math.max(1, Math.min(11, this.editStartPeriod));
    const e = Math.max(s, Math.min(11, this.editEndPeriod));
    const periods: number[] = [];
    for (let p = s; p <= e; p++) {
      periods.push(p);
    }
    let weeks = parseWeekExpression(this.editWeeksText);
    if (weeks.length === 0) {
      weeks = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16];
    }
    const record: CourseRecord = {
      id: this.editingId !== '' ? this.editingId : generateId('c'),
      name: name,
      teacher: this.editTeacher.trim(),
      location: this.editLocation.trim(),
      dayOfWeek: this.editDay,
      periods: periods,
      weeks: weeks,
      colorHex: this.editColor,
      credits: this.editCredits.trim()
    };
    AppState.upsertCourse(record);
    this.showEditorSheet = false;
    this.toast(this.editingId !== '' ? '已更新课程' : '已添加课程');
  }

  @Builder
  editorSheetBuilder() {
    Scroll() {
      Column({ space: 12 }) {
        Text(this.editingId !== '' ? '编辑课程' : '新增课程')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .width('100%')

        TextInput({ text: this.editName, placeholder: '课程名称（必填）' })
          .onChange((v: string) => { this.editName = v; })

        Row({ space: 8 }) {
          TextInput({ text: this.editLocation, placeholder: '教室地点（如 济事楼 417）' })
            .layoutWeight(1)
            .onChange((v: string) => { this.editLocation = v; })
          TextInput({ text: this.editTeacher, placeholder: '授课教师' })
            .layoutWeight(1)
            .onChange((v: string) => { this.editTeacher = v; })
        }
        .width('100%')

        // 星期选择
        Text('上课星期')
          .fontSize(12.5)
          .fontColor($r('app.color.text_secondary'))
          .width('100%')
        Row({ space: 5 }) {
          ForEach(GRID_DAYS, (d: number) => {
            Text(WEEKDAY_NAMES[d].replace('周', ''))
              .fontSize(12.5)
              .fontWeight(this.editDay === d ? FontWeight.Bold : FontWeight.Medium)
              .fontColor(this.editDay === d ? Color.White : $r('app.color.text_primary'))
              .textAlign(TextAlign.Center)
              .layoutWeight(1)
              .height(34)
              .borderRadius(10)
              .backgroundColor(this.editDay === d ? $r('app.color.accent') : $r('app.color.inner_bg'))
              .onClick(() => { this.editDay = d; })
          }, (d: number) => `ed_day_${d}`)
        }
        .width('100%')

        // 节次范围
        Row({ space: 10 }) {
          Column({ space: 4 }) {
            Text(`开始：第 ${this.editStartPeriod} 节`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
            Row({ space: 6 }) {
              Button('-').height(32).width(44).onClick(() => {
                this.editStartPeriod = Math.max(1, this.editStartPeriod - 1);
                if (this.editEndPeriod < this.editStartPeriod) {
                  this.editEndPeriod = this.editStartPeriod;
                }
              })
              Button('+').height(32).width(44).onClick(() => {
                this.editStartPeriod = Math.min(11, this.editStartPeriod + 1);
                if (this.editEndPeriod < this.editStartPeriod) {
                  this.editEndPeriod = this.editStartPeriod;
                }
              })
            }
          }
          .layoutWeight(1)
          .padding(10)
          .borderRadius(12)
          .backgroundColor($r('app.color.inner_bg'))

          Column({ space: 4 }) {
            Text(`结束：第 ${this.editEndPeriod} 节`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
            Row({ space: 6 }) {
              Button('-').height(32).width(44).onClick(() => {
                this.editEndPeriod = Math.max(this.editStartPeriod, this.editEndPeriod - 1);
              })
              Button('+').height(32).width(44).onClick(() => {
                this.editEndPeriod = Math.min(11, this.editEndPeriod + 1);
              })
            }
          }
          .layoutWeight(1)
          .padding(10)
          .borderRadius(12)
          .backgroundColor($r('app.color.inner_bg'))
        }
        .width('100%')

        // 周次预设 + 手填
        Text('上课周次（支持 1-16、1-15单、2-16双、1-4,8-12）')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .width('100%')

        Row({ space: 6 }) {
          ForEach(['1-16', '1-17', '1-15单', '2-16双'], (preset: string) => {
            Text(preset)
              .fontSize(11.5)
              .fontColor($r('app.color.accent'))
              .backgroundColor($r('app.color.accent_soft'))
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .borderRadius(999)
              .onClick(() => { this.editWeeksText = preset; })
          }, (preset: string) => `wp_${preset}`)
        }
        .width('100%')

        Row({ space: 8 }) {
          TextInput({ text: this.editWeeksText, placeholder: '1-16' })
            .layoutWeight(2)
            .onChange((v: string) => { this.editWeeksText = v; })
          TextInput({ text: this.editCredits, placeholder: '学分(可选)' })
            .layoutWeight(1)
            .onChange((v: string) => { this.editCredits = v; })
        }
        .width('100%')

        // 卡片色板
        Text('课程颜色')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .width('100%')
        Row({ space: 8 }) {
          ForEach(COURSE_COLOR_PALETTE, (hex: string) => {
            Column()
              .width(24)
              .height(24)
              .borderRadius(12)
              .backgroundColor(hex)
              .border({
                width: this.editColor === hex ? 2.5 : 0.6,
                color: this.editColor === hex ? $r('app.color.text_primary') : $r('app.color.card_border')
              })
              .onClick(() => { this.editColor = hex; })
          }, (hex: string) => `clr_${hex}`)
        }
        .width('100%')

        Row({ space: 10 }) {
          if (this.editingId !== '') {
            Button('删除课程')
              .fontColor($r('app.color.danger'))
              .backgroundColor($r('app.color.danger_soft'))
              .layoutWeight(1)
              .onClick(() => {
                AppState.deleteCourse(this.editingId);
                this.showEditorSheet = false;
                this.toast('已删除课程');
              })
          }
          Button('保存课程')
            .fontColor(Color.White)
            .backgroundColor($r('app.color.accent'))
            .layoutWeight(1)
            .onClick(() => { this.saveEditingCourse(); })
        }
        .width('100%')
        .margin({ top: 4 })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 10, bottom: 28 })
    }
    .scrollBar(BarState.Off)
  }

  @Builder
  overviewSheetBuilder() {
    Column({ space: 10 }) {
      Text(`全学期课程总览（${buildCourseOverview(AppState.courses, this.viewWeek).length} 门）`)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      if (AppState.courses.length === 0) {
        MascotEmptyView({ message: '课表还是空的，点击空白格或右上角「导入」添加课程~' })
      } else {
        Scroll() {
          Column({ space: 10 }) {
            ForEach(buildCourseOverview(AppState.courses, this.viewWeek), (grp: CourseOverviewGroup) => {
              Column({ space: 6 }) {
                Row({ space: 8 }) {
                  Column()
                    .width(4)
                    .height(18)
                    .borderRadius(2)
                    .backgroundColor(normalizeHexColor(grp.colorHex))
                  Text(grp.name)
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .layoutWeight(1)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(grp.hasClassThisWeek ? '本周有课' : (grp.status === 'finished' ? '已结课' : '未开课'))
                    .fontSize(10.5)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(grp.hasClassThisWeek ? $r('app.color.success') : $r('app.color.text_secondary'))
                    .backgroundColor(grp.hasClassThisWeek ? $r('app.color.success_soft') : $r('app.color.card_bg'))
                    .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                    .borderRadius(6)
                }
                .width('100%')

                Text(`${grp.teacher || '教师待定'} · ${grp.weeksSummary}${grp.credits ? ' · ' + grp.credits + '学分' : ''}`)
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .width('100%')

                ForEach(grp.slots, (slot: CourseOverviewSlot, idx: number) => {
                  Text(`${slot.dayLabel} ${slot.periodsLabel} (${slot.timeRange}) · ${slot.location} · ${slot.weeksText}`)
                    .fontSize(11.5)
                    .fontColor($r('app.color.text_primary'))
                    .width('100%')
                    .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                    .borderRadius(8)
                    .backgroundColor($r('app.color.card_bg'))
                }, (slot: CourseOverviewSlot, idx: number) => `ov_${grp.name}_${idx}`)
              }
              .width('100%')
              .padding(12)
              .borderRadius(14)
              .backgroundColor($r('app.color.inner_bg'))
            }, (grp: CourseOverviewGroup) => `ovg_${grp.name}`)
          }
          .padding({ bottom: 24 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: 18, right: 18, top: 10, bottom: 12 })
  }

  build() {
    NavDestination() {
      Column() {
        // 顶部周次切换栏
        Row({ space: 6 }) {
          Button('‹')
            .fontSize(16)
            .width(34)
            .height(34)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.6, color: $r('app.color.card_border') })
            .onClick(() => {
              this.viewWeek = Math.max(1, this.viewWeek - 1);
            })

          Column({ space: 1 }) {
            Text(`第 ${this.viewWeek} 周${this.viewWeek === AppState.calendar.currentWeek ? ' · 本周' : ''}`)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text(AppState.semester.name || AppState.calendar.semesterName)
              .fontSize(10.5)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
          }
          .layoutWeight(1)
          .onClick(() => {
            if (AppState.calendar.currentWeek > 0) {
              this.viewWeek = AppState.calendar.currentWeek;
            }
          })

          Button('›')
            .fontSize(16)
            .width(34)
            .height(34)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.6, color: $r('app.color.card_border') })
            .onClick(() => {
              const maxW = Math.max(18, AppState.semester.totalWeeks);
              this.viewWeek = Math.min(maxW, this.viewWeek + 1);
            })

          Button('总览')
            .fontSize(12)
            .height(34)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.6, color: $r('app.color.card_border') })
            .onClick(() => { this.showOverviewSheet = true; })

          Button('1系统导入')
            .fontSize(12)
            .height(34)
            .fontColor(Color.White)
            .backgroundColor($r('app.color.accent'))
            .onClick(() => {
              const param: WebPageParam = {
                title: '1系统课表导入',
                url: 'https://1.tongji.edu.cn',
                extractMode: 'schedule'
              };
              this.pathStack.pushPath({ name: 'CampusWeb', param: param });
            })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 6, bottom: 8 })

        // 星期表头（周一至周日）
        Row() {
          Text('节次')
            .fontSize(10)
            .fontColor($r('app.color.text_secondary'))
            .width(34)
            .textAlign(TextAlign.Center)

          ForEach(this.getWeekHeaders(), (hdr: WeekDayHeader) => {
            Column({ space: 2 }) {
              Text(hdr.label.replace('周', ''))
                .fontSize(12)
                .fontWeight(hdr.isToday ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(hdr.isToday ? Color.White : $r('app.color.text_primary'))
              Text(hdr.dateStr)
                .fontSize(9.5)
                .fontColor(hdr.isToday ? '#E6FFFFFF' : $r('app.color.text_secondary'))
            }
            .layoutWeight(1)
            .padding({ top: 5, bottom: 5 })
            .borderRadius(10)
            .backgroundColor(hdr.isToday ? $r('app.color.accent') : Color.Transparent)
          }, (hdr: WeekDayHeader) => `wh_${this.viewWeek}_${hdr.dayOfWeek}`)
        }
        .width('100%')
        .padding({ left: 6, right: 6, bottom: 6 })
        .backgroundColor($r('app.color.card_bg'))
        .border({ width: { bottom: 0.6 }, color: $r('app.color.card_border') })

        // 11 节次可滚动时间网格
        Scroll() {
          Row() {
            // 左侧节次列
            Column() {
              ForEach(TONGJI_BELL_SLOTS, (slot: BellSlot) => {
                Column({ space: 2 }) {
                  Text(`${slot.period}`)
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  Text(slot.start)
                    .fontSize(8.5)
                    .fontColor($r('app.color.text_secondary'))
                }
                .width(34)
                .height(CELL_HEIGHT)
                .justifyContent(FlexAlign.Center)
                .border({ width: { bottom: 0.4 }, color: $r('app.color.card_border') })
              }, (slot: BellSlot) => `lp_${slot.period}`)
            }
            .width(34)

            // 7 天课表列
            ForEach(GRID_DAYS, (dayOfWeek: number) => {
              Stack({ alignContent: Alignment.TopStart }) {
                // 空白格子（点击快速添加）
                Column() {
                  ForEach(TONGJI_BELL_SLOTS, (slot: BellSlot) => {
                    Column()
                      .width('100%')
                      .height(CELL_HEIGHT)
                      .border({
                        width: { bottom: 0.4, left: 0.4 },
                        color: $r('app.color.card_border')
                      })
                      .onClick(() => {
                        this.openAddSheet(dayOfWeek, slot.period);
                      })
                  }, (slot: BellSlot) => `bg_${dayOfWeek}_${slot.period}`)
                }
                .width('100%')

                // 课程色块叠加层
                ForEach(this.getCoursesForDay(dayOfWeek), (c: CourseRecord) => {
                  Column({ space: 2 }) {
                    Text(c.name)
                      .fontSize(10.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor('#111827')
                      .maxLines(3)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    if (c.location !== '') {
                      Text(`@${c.location}`)
                        .fontSize(9)
                        .fontColor('#374151')
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                  }
                  .width('94%')
                  .height(Math.max(1, (c.periods[c.periods.length - 1] ?? 1) - (c.periods[0] ?? 1) + 1) * CELL_HEIGHT - 4)
                  .padding(4)
                  .borderRadius(8)
                  .backgroundColor(normalizeHexColor(c.colorHex))
                  .alignItems(HorizontalAlign.Start)
                  .position({
                    x: '3%',
                    y: ((c.periods[0] ?? 1) - 1) * CELL_HEIGHT + 2
                  })
                  .onClick(() => {
                    this.openEditSheet(c);
                  })
                }, (c: CourseRecord) => `cc_${this.viewWeek}_${dayOfWeek}_${c.id}_${c.periods.join('_')}`)
              }
              .layoutWeight(1)
              .height(11 * CELL_HEIGHT)
            }, (dayOfWeek: number) => `col_${this.viewWeek}_${dayOfWeek}`)
          }
          .width('100%')
          .padding({ left: 6, right: 6, bottom: 24 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
      .bindSheet($$this.showEditorSheet, this.editorSheetBuilder(), {
        height: SheetSize.LARGE,
        dragBar: true,
        backgroundColor: $r('app.color.card_bg')
      })
      .bindSheet($$this.showOverviewSheet, this.overviewSheetBuilder(), {
        height: SheetSize.LARGE,
        dragBar: true,
        backgroundColor: $r('app.color.card_bg')
      })
    }
    .title('同济课表')
    .menus([
      {
        value: '添加',
        action: () => { this.openAddSheet(1, 1); }
      }
    ])
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
