import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import UnifiedPreferences from '../utils/UnifyPreference';
import examManager from '../utils/ExamManager';
import ScheduleManager from '../utils/Classes/ScheduleManager';
import * as ScheduleStorage from '../utils/ScheduleStorage';

const STUDY_FOCUS_RECORDS_KEY = 'TongjiStudyFocusRecordsV1';

interface FocusPreset {
  id: string;
  label: string;
  minutes: number; // 0 表示正计时
}

interface FocusRecord {
  id: string;
  subject: string;
  minutes: number;
  finishedAt: number;
}

const FOCUS_PRESETS: FocusPreset[] = [
  { id: 'p25', label: '25分 番茄钟', minutes: 25 },
  { id: 'p45', label: '45分 深度复习', minutes: 45 },
  { id: 'p60', label: '60分 模考刷题', minutes: 60 },
  { id: 'stopwatch', label: '自由正计时', minutes: 0 }
];

@Builder
export function StudyFocusBuilder(_name: string, _param?: Object) {
  StudyFocusPage();
}

@Component
struct StudyFocusPage {
  pathStack: NavPathStack = new NavPathStack();
  private timerId: number = -1;

  @State subjectOptions: string[] = ['自由自习'];
  @State selectedSubject: string = '自由自习';
  @State selectedPresetIndex: number = 0;

  @State isRunning: boolean = false;
  @State elapsedSeconds: number = 0;
  @State records: FocusRecord[] = [];

  aboutToAppear(): void {
    this.loadSubjects();
    this.loadRecords();
  }

  aboutToDisappear(): void {
    this.stopTimer();
  }

  private readableAccent(): string {
    if (BackgroundImage.darkMode && BackgroundImage.themeColor === 0) {
      return '#60A5FA';
    }
    return presetColor[BackgroundImage.themeColor].accentColor;
  }

  private loadSubjects(): void {
    const subjects: string[] = ['自由自习'];
    const seen: Set<string> = new Set<string>(subjects);

    // 优先拉取即将到来的考试科目
    examManager.readStoredExam();
    const now = Date.now();
    for (let i = 0; i < examManager.allExamInfo.length; i++) {
      const exam = examManager.allExamInfo[i];
      const name = (exam.name || '').trim();
      if (name.length > 0 && exam.endTimeStamp >= now && !seen.has(name)) {
        seen.add(name);
        subjects.push(name);
      }
      if (subjects.length >= 7) {
        break;
      }
    }

    // 再补充本地课表课程
    if (subjects.length < 10 && ScheduleManager.semesters.length > 0) {
      const semIndex = Math.max(0, Math.min(ScheduleManager.defaultSemester, ScheduleManager.semesters.length - 1));
      const courses = ScheduleStorage.getCourses(ScheduleManager.semesters[semIndex].createTime);
      for (let i = 0; i < courses.length; i++) {
        const name = (courses[i].name || '').trim();
        if (name.length > 0 && !seen.has(name)) {
          seen.add(name);
          subjects.push(name);
        }
        if (subjects.length >= 10) {
          break;
        }
      }
    }

    this.subjectOptions = subjects;
    if (subjects.length > 1) {
      this.selectedSubject = subjects[1];
    }
  }

  private loadRecords(): void {
    const raw = UnifiedPreferences.getSync(STUDY_FOCUS_RECORDS_KEY, '');
    if (raw.trim().length > 0) {
      try {
        const parsed = JSON.parse(raw) as FocusRecord[];
        if (Array.isArray(parsed)) {
          this.records = parsed;
          return;
        }
      } catch (_err) {
        // ignore invalid json
      }
    }
    this.records = [];
  }

  private saveRecords(next: FocusRecord[]): void {
    const trimmed = next.slice(0, 30);
    this.records = trimmed;
    UnifiedPreferences.putSync(STUDY_FOCUS_RECORDS_KEY, JSON.stringify(trimmed));
  }

  private currentTargetSeconds(): number {
    return FOCUS_PRESETS[this.selectedPresetIndex].minutes * 60;
  }

  private displaySeconds(): number {
    const target = this.currentTargetSeconds();
    if (target <= 0) {
      return this.elapsedSeconds;
    }
    return Math.max(0, target - this.elapsedSeconds);
  }

  private formatClock(totalSeconds: number): string {
    const mins = Math.floor(totalSeconds / 60);
    const secs = totalSeconds % 60;
    return `${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`;
  }

  private progressValue(): number {
    const target = this.currentTargetSeconds();
    if (target <= 0) {
      return (this.elapsedSeconds % 3600) / 36;
    }
    return Math.min(100, (this.elapsedSeconds / target) * 100);
  }

  private stopTimer(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
    this.isRunning = false;
  }

  private toggleTimer(): void {
    if (this.isRunning) {
      this.stopTimer();
      return;
    }
    this.isRunning = true;
    this.timerId = setInterval(() => {
      this.elapsedSeconds += 1;
      const target = this.currentTargetSeconds();
      if (target > 0 && this.elapsedSeconds >= target) {
        this.completeAndSaveSession(true);
      }
    }, 1000);
  }

  private resetTimer(): void {
    this.stopTimer();
    this.elapsedSeconds = 0;
  }

  private completeAndSaveSession(autoFinished: boolean = false): void {
    const focusedMins = Math.max(1, Math.round(this.elapsedSeconds / 60));
    const hadEnoughTime = this.elapsedSeconds >= 60 || autoFinished;
    this.stopTimer();
    this.elapsedSeconds = 0;

    if (!hadEnoughTime) {
      this.getUIContext().getPromptAction().showToast({
        message: '专注满 1 分钟即可计入今日学习记录',
        duration: 1600
      });
      return;
    }

    const next: FocusRecord[] = [];
    next.push({
      id: `focus_${Date.now()}`,
      subject: this.selectedSubject,
      minutes: focusedMins,
      finishedAt: Date.now()
    });
    for (let i = 0; i < this.records.length; i++) {
      next.push(this.records[i]);
    }
    this.saveRecords(next);
    this.getUIContext().getPromptAction().showToast({
      message: `已完成「${this.selectedSubject}」${focusedMins} 分钟专注`,
      duration: 2000
    });
  }

  private todayMinutes(): number {
    const startOfToday = new Date();
    startOfToday.setHours(0, 0, 0, 0);
    const threshold = startOfToday.getTime();
    let total = 0;
    for (let i = 0; i < this.records.length; i++) {
      if (this.records[i].finishedAt >= threshold) {
        total += this.records[i].minutes;
      }
    }
    return total;
  }

  private totalMinutes(): number {
    let total = 0;
    for (let i = 0; i < this.records.length; i++) {
      total += this.records[i].minutes;
    }
    return total;
  }

  private formatRecordTime(ts: number): string {
    const d = new Date(ts);
    const mm = (d.getMonth() + 1).toString().padStart(2, '0');
    const dd = d.getDate().toString().padStart(2, '0');
    const hh = d.getHours().toString().padStart(2, '0');
    const min = d.getMinutes().toString().padStart(2, '0');
    return `${mm}-${dd} ${hh}:${min}`;
  }

  build() {
    NavDestination() {
      List({ space: 12 }) {
        // 1. 顶部今日专注数据条
        ListItem() {
          Row({ space: 10 }) {
            Column({ space: 3 }) {
              Text(`${this.todayMinutes()} 分钟`)
                .fontSize('18fp')
                .fontWeight(FontWeight.Bold)
                .fontColor(this.readableAccent())
                .fontFeature('"tnum" on')
              Text('今日专注')
                .fontSize('11.5fp')
                .fontColor($r('app.color.transparent_text'))
            }
            .layoutWeight(1)
            .padding({ top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor(BackgroundImage.cardBgColor)
            .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })

            Column({ space: 3 }) {
              Text(`${this.records.length} 次`)
                .fontSize('18fp')
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.normal_text'))
                .fontFeature('"tnum" on')
              Text('累计完成')
                .fontSize('11.5fp')
                .fontColor($r('app.color.transparent_text'))
            }
            .layoutWeight(1)
            .padding({ top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor(BackgroundImage.cardBgColor)
            .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })

            Column({ space: 3 }) {
              Text(`${this.totalMinutes()} 分钟`)
                .fontSize('18fp')
                .fontWeight(FontWeight.Bold)
                .fontColor('#0D9488')
                .fontFeature('"tnum" on')
              Text('累计时长')
                .fontSize('11.5fp')
                .fontColor($r('app.color.transparent_text'))
            }
            .layoutWeight(1)
            .padding({ top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor(BackgroundImage.cardBgColor)
            .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
          }
          .width('100%')
        }

        // 2. 复习科目横向快捷选择（自动联动考试科目与课表）
        ListItem() {
          Column({ space: 8 }) {
            Row() {
              Text('当前专注科目')
                .fontSize('13.5fp')
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.normal_text'))
                .layoutWeight(1)
              Text('自动关联考试与课表')
                .fontSize('11fp')
                .fontColor($r('app.color.transparent_text'))
            }
            .width('100%')

            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.subjectOptions, (subject: string) => {
                  Text(subject)
                    .fontSize('12.5fp')
                    .fontWeight(this.selectedSubject === subject ? FontWeight.Bold : FontWeight.Medium)
                    .fontColor(this.selectedSubject === subject ? Color.White : $r('app.color.normal_text'))
                    .padding({ left: 12, right: 12, top: 7, bottom: 7 })
                    .borderRadius(16)
                    .backgroundColor(this.selectedSubject === subject
                      ? this.readableAccent()
                      : BackgroundImage.subtleBgColor)
                    .onClick(() => {
                      if (!this.isRunning) {
                        this.selectedSubject = subject;
                      } else {
                        this.getUIContext().getPromptAction().showToast({
                          message: '请先暂停计时再切换科目',
                          duration: 1200
                        });
                      }
                    })
                }, (subject: string) => `sub_${subject}`)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .borderRadius(20)
          .backgroundColor(BackgroundImage.cardBgColor)
          .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
        }

        // 3. 主计时圆环卡片
        ListItem() {
          Column({ space: 18 }) {
            // 模式选择胶囊
            Row({ space: 6 }) {
              ForEach(FOCUS_PRESETS, (preset: FocusPreset, idx: number) => {
                Text(preset.label)
                  .layoutWeight(1)
                  .padding({ top: 7, bottom: 7, left: 4, right: 4 })
                  .textAlign(TextAlign.Center)
                  .fontSize('11.5fp')
                  .fontWeight(this.selectedPresetIndex === idx ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor(this.selectedPresetIndex === idx ? Color.White : $r('app.color.normal_text'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .borderRadius(12)
                  .backgroundColor(this.selectedPresetIndex === idx
                    ? this.readableAccent()
                    : BackgroundImage.subtleBgColor)
                  .onClick(() => {
                    if (!this.isRunning) {
                      this.selectedPresetIndex = idx;
                      this.elapsedSeconds = 0;
                    }
                  })
              }, (preset: FocusPreset) => preset.id)
            }
            .width('100%')

            // 居中圆环计时器
            Stack({ alignContent: Alignment.Center }) {
              Progress({ value: this.progressValue(), total: 100, type: ProgressType.Ring })
                .width(210)
                .height(210)
                .color(this.readableAccent())
                .backgroundColor(BackgroundImage.darkMode ? '#22FFFFFF' : '#140B4EA2')
                .style({ strokeWidth: 12 })

              Column({ space: 6 }) {
                Text(this.selectedSubject)
                  .fontSize('13fp')
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.transparent_text'))
                  .maxLines(1)
                  .constraintSize({ maxWidth: 150 })
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(this.formatClock(this.displaySeconds()))
                  .fontSize('42fp')
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.normal_text'))
                  .fontFeature('"tnum" on')
                Text(this.isRunning
                  ? '专注进行中 · 保持心流'
                  : (this.elapsedSeconds > 0 ? '已暂停' : '准备就绪'))
                  .fontSize('11.5fp')
                  .fontColor(this.isRunning ? '#0D9488' : $r('app.color.transparent_text'))
              }
              .alignItems(HorizontalAlign.Center)
            }
            .width('100%')
            .padding({ top: 6, bottom: 6 })

            // 操作按钮
            Row({ space: 10 }) {
              if (this.elapsedSeconds > 0) {
                Button('重置')
                  .height(44)
                  .padding({ left: 18, right: 18 })
                  .fontSize('14fp')
                  .fontColor($r('app.color.normal_text'))
                  .backgroundColor(BackgroundImage.subtleBgColor)
                  .borderRadius(22)
                  .onClick(() => this.resetTimer())
              }

              Button(this.isRunning ? '暂停专注' : (this.elapsedSeconds > 0 ? '继续专注' : '开始专注'))
                .layoutWeight(1)
                .height(44)
                .fontSize('15fp')
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .backgroundColor(this.isRunning ? '#D97706' : this.readableAccent())
                .borderRadius(22)
                .onClick(() => this.toggleTimer())

              if (this.elapsedSeconds >= 60) {
                Button('完成并记录')
                  .height(44)
                  .padding({ left: 16, right: 16 })
                  .fontSize('13.5fp')
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
                  .backgroundColor('#0D9488')
                  .borderRadius(22)
                  .onClick(() => this.completeAndSaveSession(false))
              }
            }
            .width('100%')
          }
          .width('100%')
          .padding(16)
          .borderRadius(22)
          .backgroundColor(BackgroundImage.cardBgColor)
          .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
          .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)
        }

        // 4. 最近专注记录
        ListItem() {
          Column({ space: 10 }) {
            Row() {
              Text('近期专注记录')
                .fontSize('14.5fp')
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.normal_text'))
                .layoutWeight(1)
              if (this.records.length > 0) {
                Text(`最近 ${Math.min(this.records.length, 10)} 条`)
                  .fontSize('11.5fp')
                  .fontColor($r('app.color.transparent_text'))
              }
            }
            .width('100%')

            if (this.records.length === 0) {
              Text('完成一次专注后，这里会自动沉淀你的自习足迹。')
                .fontSize('12.5fp')
                .fontColor($r('app.color.transparent_text'))
                .width('100%')
                .padding({ top: 8, bottom: 8 })
            } else {
              ForEach(this.records.slice(0, 10), (rec: FocusRecord) => {
                Row() {
                  Column({ space: 2 }) {
                    Text(rec.subject)
                      .fontSize('13.5fp')
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.normal_text'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(this.formatRecordTime(rec.finishedAt))
                      .fontSize('11.5fp')
                      .fontColor($r('app.color.transparent_text'))
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text(`+${rec.minutes} 分钟`)
                    .fontSize('13fp')
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#0D9488')
                    .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                    .borderRadius(10)
                    .backgroundColor(BackgroundImage.darkMode ? '#1F0D9488' : '#120D9488')
                }
                .width('100%')
                .padding({ left: 12, right: 12, top: 10, bottom: 10 })
                .borderRadius(14)
                .backgroundColor(BackgroundImage.subtleBgColor)
              }, (rec: FocusRecord) => rec.id)
            }
          }
          .width('100%')
          .padding(14)
          .borderRadius(20)
          .backgroundColor(BackgroundImage.cardBgColor)
          .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
        }
      }
      .width('100%')
      .height('100%')
      .padding({ left: 14, right: 14, top: 8 })
      .contentEndOffset(32)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .title('专注自习', {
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
