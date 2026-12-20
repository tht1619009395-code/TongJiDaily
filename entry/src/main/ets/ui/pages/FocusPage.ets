import { SegmentedPill } from '../components/CommonWidgets';

const PRESET_MINUTES: number[] = [25, 45, 60];

@Builder
export function FocusPageBuilder() {
  FocusPage()
}

@ComponentV2
export struct FocusPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local presetIdx: number = 0;
  @Local totalSeconds: number = 25 * 60;
  @Local remainSeconds: number = 25 * 60;
  @Local running: boolean = false;
  @Local finishedSessions: number = 0;
  private timerId: number = -1;

  aboutToDisappear(): void {
    this.stopTimer();
  }

  private stopTimer(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
    this.running = false;
  }

  private selectPreset(idx: number): void {
    this.stopTimer();
    this.presetIdx = idx;
    this.totalSeconds = PRESET_MINUTES[idx] * 60;
    this.remainSeconds = this.totalSeconds;
  }

  private toggleRun(): void {
    if (this.running) {
      this.stopTimer();
      return;
    }
    if (this.remainSeconds <= 0) {
      this.remainSeconds = this.totalSeconds;
    }
    this.running = true;
    this.timerId = setInterval(() => {
      if (this.remainSeconds > 1) {
        this.remainSeconds -= 1;
      } else {
        this.remainSeconds = 0;
        this.stopTimer();
        this.finishedSessions += 1;
        this.getUIContext().getPromptAction().showToast({
          message: '专注完成！休息一下喝口水吧~',
          duration: 3000
        });
      }
    }, 1000);
  }

  private resetTimer(): void {
    this.stopTimer();
    this.remainSeconds = this.totalSeconds;
  }

  private clockText(): string {
    const m = Math.floor(this.remainSeconds / 60).toString().padStart(2, '0');
    const s = (this.remainSeconds % 60).toString().padStart(2, '0');
    return `${m}:${s}`;
  }

  private progressValue(): number {
    if (this.totalSeconds <= 0) {
      return 0;
    }
    return Math.round(((this.totalSeconds - this.remainSeconds) / this.totalSeconds) * 100);
  }

  build() {
    NavDestination() {
      Column({ space: 20 }) {
        SegmentedPill({
          options: ['25 分钟 · 番茄', '45 分钟 · 课堂', '60 分钟 · 深度'],
          selectedIndex: this.presetIdx,
          onSelect: (idx: number) => { this.selectPreset(idx); }
        })

        // 环形专注进度表盘
        Column({ space: 14 }) {
          Stack({ alignContent: Alignment.Center }) {
            Progress({ value: this.progressValue(), total: 100, type: ProgressType.Ring })
              .width(228)
              .height(228)
              .color($r('app.color.accent'))
              .backgroundColor($r('app.color.accent_soft'))
              .style({ strokeWidth: 14 })

            Column({ space: 6 }) {
              Text(this.clockText())
                .fontSize(44)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Text(this.running ? '沉浸自习中...' : (this.remainSeconds === 0 ? '本轮已完成' : '准备开始专注'))
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
            }
          }

          Text(`本次已累计完成 ${this.finishedSessions} 轮专注`)
            .fontSize(12.5)
            .fontColor($r('app.color.accent'))
            .backgroundColor($r('app.color.accent_soft'))
            .padding({ left: 12, right: 12, top: 5, bottom: 5 })
            .borderRadius(999)
        }
        .width('100%')
        .padding({ top: 28, bottom: 28 })
        .borderRadius(24)
        .backgroundColor($r('app.color.card_bg'))
        .border({ width: 0.7, color: $r('app.color.card_border') })

        Row({ space: 12 }) {
          Button(this.running ? '暂停专注' : '开始专注')
            .layoutWeight(1.5)
            .height(48)
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .backgroundColor($r('app.color.accent'))
            .onClick(() => { this.toggleRun(); })

          Button('重置')
            .layoutWeight(1)
            .height(48)
            .fontSize(15)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.7, color: $r('app.color.card_border') })
            .onClick(() => { this.resetTimer(); })
        }
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .padding({ left: 18, right: 18, top: 14, bottom: 28 })
      .backgroundColor($r('app.color.page_bg'))
    }
    .title('专注自习室')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
