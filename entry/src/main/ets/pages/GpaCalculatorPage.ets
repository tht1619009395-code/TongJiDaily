import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import UnifiedPreferences from '../utils/UnifyPreference';
import ScheduleManager from '../utils/Classes/ScheduleManager';
import * as ScheduleStorage from '../utils/ScheduleStorage';
import {
  calculateTargetGpaPlan,
  calculateTongjiGpa,
  GpaCourseEntry,
  GpaSummary,
  levelToTongjiGpa5,
  resolveCourseLevel,
  TargetGpaPlan,
  TONGJI_GRADE_LEVELS,
  TongjiGradeLevel
} from '../utils/tongji/TongjiGpaUtils';

const GPA_STORAGE_KEY = 'TongjiGpaCoursesV1';

@Builder
export function GpaCalculatorBuilder(_name: string, _param?: Object) {
  GpaCalculatorPage();
}

@Component
struct GpaCalculatorPage {
  pathStack: NavPathStack = new NavPathStack();
  @State courses: GpaCourseEntry[] = [];
  @State summary: GpaSummary = calculateTongjiGpa([]);

  // 添加课程表单状态
  @State showAddForm: boolean = false;
  @State newCourseName: string = '';
  @State newCourseCredits: string = '3.0';
  @State newCourseLevel: TongjiGradeLevel = '优';

  // 目标绩点反推器状态
  @State showTargetCalc: boolean = false;
  @State targetGpaText: string = '4.5';
  @State remainingCreditsText: string = '18';

  aboutToAppear(): void {
    this.loadSavedCourses();
  }

  private readableAccent(): string {
    if (BackgroundImage.darkMode && BackgroundImage.themeColor === 0) {
      return '#60A5FA';
    }
    return presetColor[BackgroundImage.themeColor].accentColor;
  }

  private levelBadgeColor(level: TongjiGradeLevel): string {
    switch (level) {
      case '优':
        return '#16A34A';
      case '良':
        return BackgroundImage.darkMode ? '#3B82F6' : '#0B4EA2';
      case '中':
        return '#D97706';
      case '及格':
        return '#EA580C';
      default:
        return '#DC2626';
    }
  }

  private loadSavedCourses(): void {
    const raw = UnifiedPreferences.getSync(GPA_STORAGE_KEY, '');
    if (raw.trim().length > 0) {
      try {
        const parsed = JSON.parse(raw) as GpaCourseEntry[];
        if (Array.isArray(parsed)) {
          this.courses = parsed;
          this.recompute();
          return;
        }
      } catch (_err) {
        // ignore invalid stored payload
      }
    }
    this.courses = [];
    this.recompute();
  }

  private persistCourses(): void {
    UnifiedPreferences.putSync(GPA_STORAGE_KEY, JSON.stringify(this.courses));
  }

  private recompute(): void {
    this.summary = calculateTongjiGpa(this.courses);
  }

  private updateCourseList(next: GpaCourseEntry[]): void {
    this.courses = next;
    this.recompute();
    this.persistCourses();
  }

  private importFromLocalSchedule(): void {
    if (ScheduleManager.semesters.length === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '本地暂无课表，请先导入课表或手动添加课程',
        duration: 1800
      });
      return;
    }
    const semIndex = Math.max(0, Math.min(ScheduleManager.defaultSemester, ScheduleManager.semesters.length - 1));
    const sem = ScheduleManager.semesters[semIndex];
    const scheduleCourses = ScheduleStorage.getCourses(sem.createTime);
    if (scheduleCourses.length === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '当前默认学期暂无课程，请先在线导入课表',
        duration: 1800
      });
      return;
    }

    const existingNames: Set<string> = new Set<string>();
    for (let i = 0; i < this.courses.length; i++) {
      existingNames.add(this.courses[i].name.trim());
    }

    const next: GpaCourseEntry[] = [];
    for (let i = 0; i < this.courses.length; i++) {
      next.push(this.courses[i]);
    }

    let addedCount = 0;
    for (let i = 0; i < scheduleCourses.length; i++) {
      const c = scheduleCourses[i];
      const name = (c.name || '').trim();
      if (name.length === 0 || existingNames.has(name)) {
        continue;
      }
      existingNames.add(name);
      const parsedCredits = parseFloat(c.credits || '');
      const credits = (!isNaN(parsedCredits) && parsedCredits > 0) ? Number(parsedCredits.toFixed(1)) : 2.0;
      next.push({
        id: `sch_${Date.now()}_${i}`,
        name: name,
        credits: credits,
        inputMode: 'level',
        level: '优',
        score: 92
      });
      addedCount++;
    }

    if (addedCount === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '课表中的课程已全部在列表中',
        duration: 1600
      });
      return;
    }
    this.updateCourseList(next);
    this.getUIContext().getPromptAction().showToast({
      message: `已从当前课表导入 ${addedCount} 门课程，可点击等级预估绩点`,
      duration: 2000
    });
  }

  private addManualCourse(): void {
    const trimmed = this.newCourseName.trim();
    if (trimmed.length === 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '请输入课程名称',
        duration: 1400
      });
      return;
    }
    const parsedCredits = parseFloat(this.newCourseCredits);
    const credits = (!isNaN(parsedCredits) && parsedCredits > 0 && parsedCredits <= 30)
      ? Number(parsedCredits.toFixed(1))
      : 2.0;

    const next: GpaCourseEntry[] = [];
    next.push({
      id: `manual_${Date.now()}`,
      name: trimmed,
      credits: credits,
      inputMode: 'level',
      level: this.newCourseLevel,
      score: 92
    });
    for (let i = 0; i < this.courses.length; i++) {
      next.push(this.courses[i]);
    }
    this.updateCourseList(next);
    this.newCourseName = '';
    this.showAddForm = false;
  }

  private setCourseLevel(index: number, level: TongjiGradeLevel): void {
    const next: GpaCourseEntry[] = [];
    for (let i = 0; i < this.courses.length; i++) {
      const item = this.courses[i];
      if (i === index) {
        next.push({
          id: item.id,
          name: item.name,
          credits: item.credits,
          inputMode: 'level',
          level: level,
          score: item.score
        });
      } else {
        next.push(item);
      }
    }
    this.updateCourseList(next);
  }

  private toggleCourseInputMode(index: number): void {
    const next: GpaCourseEntry[] = [];
    for (let i = 0; i < this.courses.length; i++) {
      const item = this.courses[i];
      if (i === index) {
        next.push({
          id: item.id,
          name: item.name,
          credits: item.credits,
          inputMode: item.inputMode === 'level' ? 'score' : 'level',
          level: item.level,
          score: item.score
        });
      } else {
        next.push(item);
      }
    }
    this.updateCourseList(next);
  }

  private setCourseScore(index: number, raw: string): void {
    const parsed = parseFloat(raw);
    const score = isNaN(parsed) ? 0 : Math.max(0, Math.min(100, parsed));
    const next: GpaCourseEntry[] = [];
    for (let i = 0; i < this.courses.length; i++) {
      const item = this.courses[i];
      if (i === index) {
        next.push({
          id: item.id,
          name: item.name,
          credits: item.credits,
          inputMode: 'score',
          level: item.level,
          score: score
        });
      } else {
        next.push(item);
      }
    }
    this.updateCourseList(next);
  }

  private stepCourseCredits(index: number, delta: number): void {
    const next: GpaCourseEntry[] = [];
    for (let i = 0; i < this.courses.length; i++) {
      const item = this.courses[i];
      if (i === index) {
        const updated = Math.max(0.5, Math.min(20, Number((item.credits + delta).toFixed(1))));
        next.push({
          id: item.id,
          name: item.name,
          credits: updated,
          inputMode: item.inputMode,
          level: item.level,
          score: item.score
        });
      } else {
        next.push(item);
      }
    }
    this.updateCourseList(next);
  }

  private removeCourse(index: number): void {
    const next: GpaCourseEntry[] = [];
    for (let i = 0; i < this.courses.length; i++) {
      if (i !== index) {
        next.push(this.courses[i]);
      }
    }
    this.updateCourseList(next);
  }

  private clearAllCourses(): void {
    if (this.courses.length === 0) {
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '清空课程列表',
      message: '确认清空所有已添加的绩点测算课程吗？不会影响本地课表。',
      autoCancel: true,
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '清空',
        fontColor: $r('app.color.red'),
        action: () => {
          this.updateCourseList([]);
        }
      }
    });
  }

  private currentTargetPlan(): TargetGpaPlan {
    const remaining = parseFloat(this.remainingCreditsText);
    const target = parseFloat(this.targetGpaText);
    return calculateTargetGpaPlan(
      this.summary.totalCredits,
      this.summary.gpa5,
      isNaN(remaining) ? 0 : remaining,
      isNaN(target) ? 4.5 : Math.max(0, Math.min(5.0, target))
    );
  }

  @Builder
  heroSummaryCard() {
    Column({ space: 14 }) {
      Row() {
        Column({ space: 4 }) {
          Text('同济 5.0 制加权绩点')
            .fontSize('12.5fp')
            .fontColor('#D9FFFFFF')
          Row({ space: 6 }) {
            Text(this.summary.totalCredits > 0 ? this.summary.gpa5.toFixed(3) : '0.000')
              .fontSize('36fp')
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .fontFeature('"tnum" on')
            Text('/ 5.00')
              .fontSize('14fp')
              .fontColor('#B3FFFFFF')
              .margin({ bottom: 4 })
          }
          .alignItems(VerticalAlign.Bottom)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Column({ space: 4 }) {
          Text(`${this.courses.length} 门课程`)
            .fontSize('12fp')
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .borderRadius(12)
            .backgroundColor('#2BFFFFFF')
          Text('优5 · 良4 · 中3 · 及格2')
            .fontSize('10.5fp')
            .fontColor('#CCFFFFFF')
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text(this.summary.totalCredits > 0 ? this.summary.gpa4.toFixed(2) : '--')
            .fontSize('17fp')
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .fontFeature('"tnum" on')
          Text('标准 4.0 制')
            .fontSize('11fp')
            .fontColor('#CCFFFFFF')
        }
        .layoutWeight(1)
        .padding({ top: 9, bottom: 9 })
        .borderRadius(14)
        .backgroundColor('#24FFFFFF')

        Column({ space: 2 }) {
          Text(this.summary.totalCredits > 0 ? this.summary.weightedScore.toFixed(1) : '--')
            .fontSize('17fp')
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .fontFeature('"tnum" on')
          Text('加权均分')
            .fontSize('11fp')
            .fontColor('#CCFFFFFF')
        }
        .layoutWeight(1)
        .padding({ top: 9, bottom: 9 })
        .borderRadius(14)
        .backgroundColor('#24FFFFFF')

        Column({ space: 2 }) {
          Text(this.summary.totalCredits.toFixed(1))
            .fontSize('17fp')
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .fontFeature('"tnum" on')
          Text('总学分')
            .fontSize('11fp')
            .fontColor('#CCFFFFFF')
        }
        .layoutWeight(1)
        .padding({ top: 9, bottom: 9 })
        .borderRadius(14)
        .backgroundColor('#24FFFFFF')
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 18, bottom: 16 })
    .borderRadius(22)
    .linearGradient({
      angle: 135,
      colors: BackgroundImage.darkMode
        ? [['#164488', 0.0], ['#0B2752', 1.0]]
        : [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
    })
    .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_SM)
  }

  @Builder
  actionStrip() {
    Row({ space: 8 }) {
      Button('从课表导入')
        .layoutWeight(1)
        .height(38)
        .fontSize('13fp')
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .backgroundColor(this.readableAccent())
        .borderRadius(19)
        .onClick(() => this.importFromLocalSchedule())

      Button(this.showAddForm ? '收起添加' : '+ 手动添加')
        .layoutWeight(1)
        .height(38)
        .fontSize('13fp')
        .fontWeight(FontWeight.Medium)
        .fontColor(this.readableAccent())
        .backgroundColor(BackgroundImage.darkMode ? '#2260A5FA' : '#140B4EA2')
        .borderRadius(19)
        .onClick(() => {
          this.showAddForm = !this.showAddForm;
        })

      Button('目标反推')
        .height(38)
        .padding({ left: 14, right: 14 })
        .fontSize('13fp')
        .fontWeight(FontWeight.Medium)
        .fontColor(this.showTargetCalc ? Color.White : $r('app.color.normal_text'))
        .backgroundColor(this.showTargetCalc ? '#0D9488' : BackgroundImage.cardBgColor)
        .border({
          width: this.showTargetCalc ? 0 : BackgroundImage.cardBorderWidth,
          color: BackgroundImage.cardBorderColor
        })
        .borderRadius(19)
        .onClick(() => {
          this.showTargetCalc = !this.showTargetCalc;
        })
    }
    .width('100%')
  }

  @Builder
  addCourseCard() {
    Column({ space: 10 }) {
      Text('添加测算课程')
        .fontSize('14.5fp')
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.normal_text'))
        .width('100%')

      Row({ space: 8 }) {
        TextInput({ placeholder: '课程名（如：高等数学A）', text: this.newCourseName })
          .layoutWeight(2)
          .height(40)
          .fontSize('13.5fp')
          .borderRadius(12)
          .onChange((val: string) => {
            this.newCourseName = val;
          })

        TextInput({ placeholder: '学分', text: this.newCourseCredits })
          .layoutWeight(1)
          .height(40)
          .fontSize('13.5fp')
          .type(InputType.NUMBER_DECIMAL)
          .borderRadius(12)
          .onChange((val: string) => {
            this.newCourseCredits = val;
          })
      }
      .width('100%')

      Row({ space: 6 }) {
        ForEach(TONGJI_GRADE_LEVELS, (lv: TongjiGradeLevel) => {
          Text(lv)
            .layoutWeight(1)
            .height(32)
            .textAlign(TextAlign.Center)
            .fontSize('12.5fp')
            .fontWeight(this.newCourseLevel === lv ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.newCourseLevel === lv ? Color.White : $r('app.color.normal_text'))
            .borderRadius(10)
            .backgroundColor(this.newCourseLevel === lv ? this.levelBadgeColor(lv) : BackgroundImage.subtleBgColor)
            .onClick(() => {
              this.newCourseLevel = lv;
            })
        }, (lv: TongjiGradeLevel) => `new_lv_${lv}`)
      }
      .width('100%')

      Button('添加到绩点列表')
        .width('100%')
        .height(38)
        .fontSize('13.5fp')
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .backgroundColor(this.readableAccent())
        .borderRadius(12)
        .onClick(() => this.addManualCourse())
    }
    .width('100%')
    .padding(14)
    .borderRadius(20)
    .backgroundColor(BackgroundImage.cardBgColor)
    .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
  }

  @Builder
  targetGpaCard() {
    Column({ space: 10 }) {
      Row() {
        Text('目标绩点反推器')
          .fontSize('14.5fp')
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.normal_text'))
          .layoutWeight(1)
        Text('保研 / 奖学金规划')
          .fontSize('11.5fp')
          .fontColor('#0D9488')
      }
      .width('100%')

      Row({ space: 10 }) {
        Column({ space: 4 }) {
          Text('目标 5.0 绩点')
            .fontSize('11.5fp')
            .fontColor($r('app.color.transparent_text'))
          TextInput({ text: this.targetGpaText, placeholder: '4.5' })
            .height(38)
            .fontSize('14fp')
            .type(InputType.NUMBER_DECIMAL)
            .borderRadius(10)
            .onChange((v: string) => {
              this.targetGpaText = v;
            })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Column({ space: 4 }) {
          Text('后续预计学分')
            .fontSize('11.5fp')
            .fontColor($r('app.color.transparent_text'))
          TextInput({ text: this.remainingCreditsText, placeholder: '18' })
            .height(38)
            .fontSize('14fp')
            .type(InputType.NUMBER_DECIMAL)
            .borderRadius(10)
            .onChange((v: string) => {
              this.remainingCreditsText = v;
            })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')

      Text(this.currentTargetPlan().message)
        .fontSize('12.5fp')
        .lineHeight('18fp')
        .fontWeight(FontWeight.Medium)
        .fontColor(this.currentTargetPlan().possible ? '#0D9488' : $r('app.color.red'))
        .width('100%')
        .padding({ left: 12, right: 12, top: 9, bottom: 9 })
        .borderRadius(12)
        .backgroundColor(this.currentTargetPlan().possible
          ? (BackgroundImage.darkMode ? '#1F0D9488' : '#120D9488')
          : (BackgroundImage.darkMode ? '#22EF4444' : '#12DC2626'))
    }
    .width('100%')
    .padding(14)
    .borderRadius(20)
    .backgroundColor(BackgroundImage.cardBgColor)
    .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
  }

  @Builder
  courseItemCard(course: GpaCourseEntry, index: number) {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Column({ space: 3 }) {
          Text(course.name)
            .fontSize('14.5fp')
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.normal_text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Row({ space: 8 }) {
            Text(`${course.credits.toFixed(1)} 学分`)
              .fontSize('11.5fp')
              .fontColor(this.readableAccent())
              .fontWeight(FontWeight.Medium)
            Text(`绩点 ${levelToTongjiGpa5(resolveCourseLevel(course)).toFixed(1)}`)
              .fontSize('11.5fp')
              .fontColor(this.levelBadgeColor(resolveCourseLevel(course)))
              .fontWeight(FontWeight.Bold)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        // 学分微调 -0.5 / +0.5
        Row({ space: 4 }) {
          Text('−')
            .width(26)
            .height(26)
            .textAlign(TextAlign.Center)
            .fontSize('14fp')
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.normal_text'))
            .borderRadius(8)
            .backgroundColor(BackgroundImage.subtleBgColor)
            .onClick(() => this.stepCourseCredits(index, -0.5))

          Text('+')
            .width(26)
            .height(26)
            .textAlign(TextAlign.Center)
            .fontSize('14fp')
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.normal_text'))
            .borderRadius(8)
            .backgroundColor(BackgroundImage.subtleBgColor)
            .onClick(() => this.stepCourseCredits(index, 0.5))
        }

        Text(course.inputMode === 'level' ? '按分数' : '按等级')
          .fontSize('11fp')
          .fontColor(this.readableAccent())
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .borderRadius(10)
          .backgroundColor(BackgroundImage.darkMode ? '#2260A5FA' : '#120B4EA2')
          .onClick(() => this.toggleCourseInputMode(index))

        Text('删')
          .fontSize('11.5fp')
          .fontColor($r('app.color.red'))
          .padding({ left: 7, right: 7, top: 4, bottom: 4 })
          .borderRadius(10)
          .backgroundColor(BackgroundImage.darkMode ? '#22EF4444' : '#12DC2626')
          .onClick(() => this.removeCourse(index))
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (course.inputMode === 'level') {
        Row({ space: 6 }) {
          ForEach(TONGJI_GRADE_LEVELS, (lv: TongjiGradeLevel) => {
            Text(lv)
              .layoutWeight(1)
              .height(30)
              .textAlign(TextAlign.Center)
              .fontSize('12fp')
              .fontWeight(course.level === lv ? FontWeight.Bold : FontWeight.Medium)
              .fontColor(course.level === lv ? Color.White : $r('app.color.normal_text'))
              .borderRadius(9)
              .backgroundColor(course.level === lv ? this.levelBadgeColor(lv) : BackgroundImage.subtleBgColor)
              .onClick(() => this.setCourseLevel(index, lv))
          }, (lv: TongjiGradeLevel) => `${course.id}_lv_${lv}`)
        }
        .width('100%')
      } else {
        Row({ space: 10 }) {
          Text('百分制分数')
            .fontSize('12.5fp')
            .fontColor($r('app.color.transparent_text'))
          TextInput({ text: course.score.toString(), placeholder: '0-100' })
            .layoutWeight(1)
            .height(34)
            .fontSize('13.5fp')
            .type(InputType.NUMBER_DECIMAL)
            .borderRadius(10)
            .onChange((val: string) => this.setCourseScore(index, val))
          Text(`→ ${resolveCourseLevel(course)} (${levelToTongjiGpa5(resolveCourseLevel(course)).toFixed(1)})`)
            .fontSize('12.5fp')
            .fontWeight(FontWeight.Bold)
            .fontColor(this.levelBadgeColor(resolveCourseLevel(course)))
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 12 })
    .borderRadius(18)
    .backgroundColor(BackgroundImage.cardBgColor)
    .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
    .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)
  }

  build() {
    NavDestination() {
      List({ space: 12 }) {
        ListItem() {
          this.heroSummaryCard()
        }

        ListItem() {
          this.actionStrip()
        }

        if (this.showAddForm) {
          ListItem() {
            this.addCourseCard()
          }
        }

        if (this.showTargetCalc) {
          ListItem() {
            this.targetGpaCard()
          }
        }

        if (this.courses.length === 0) {
          ListItem() {
            Column({ space: 10 }) {
              Text('还没有待测算的课程')
                .fontSize('15fp')
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.normal_text'))
              Text('点击上方「从课表导入」可一键同步本学期所有课程与学分，随时模拟期末绩点走势。')
                .fontSize('12.5fp')
                .lineHeight('18fp')
                .fontColor($r('app.color.transparent_text'))
                .textAlign(TextAlign.Center)
            }
            .width('100%')
            .padding({ left: 20, right: 20, top: 28, bottom: 28 })
            .borderRadius(20)
            .backgroundColor(BackgroundImage.cardBgColor)
            .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
          }
        } else {
          ListItem() {
            Row() {
              Text(`课程成绩明细（优${this.summary.excellentCount} 良${this.summary.goodCount} 中${this.summary.mediumCount} 及格${this.summary.passCount}）`)
                .fontSize('12.5fp')
                .fontColor($r('app.color.transparent_text'))
                .layoutWeight(1)
              Text('清空')
                .fontSize('12.5fp')
                .fontColor($r('app.color.red'))
                .onClick(() => this.clearAllCourses())
            }
            .width('100%')
            .padding({ left: 4, right: 4, top: 2 })
          }

          ForEach(this.courses, (course: GpaCourseEntry, index: number) => {
            ListItem() {
              this.courseItemCard(course, index)
            }
          }, (course: GpaCourseEntry) => course.id)
        }
      }
      .width('100%')
      .height('100%')
      .padding({ left: 14, right: 14, top: 8 })
      .contentEndOffset(32)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .title('同济绩点计算器', {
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
  }
}
