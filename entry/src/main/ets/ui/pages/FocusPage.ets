import { window } from '@kit.ArkUI';
import AppState from '../../core/store/AppState';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { GlassIconButton, ImmersiveTopBar, SegmentedPill } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

const PRESET_MINUTES: number[] = [25, 45, 60, 5];

@Builder
export function FocusPageBuilder() {
  FocusPage()
}

@ComponentV2
export struct FocusPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local presetIdx: number = 0;
  @Local customMinutes: number = 25;
  @Local totalSeconds: number = 25 * 60;
  @Local remainSeconds: number = 25 * 60;
  @Local running: boolean = false;
  @Local taskLabel: string = '';
  @Local keepAwake: boolean = true;
  private timerId: number = -1;

  aboutToDisappear(): void {
    this.stopTimer();
    this.applyScreenAwake(false);
  }

  private applyScreenAwake(on: boolean): void {
    const ctx = AppState.getHostContext();
    if (ctx === null) {
      return;
    }
    window.getLastWindow(ctx).then((win: window.Window) => {
      win.setWindowKeepScreenOn(on).catch(() => {});
    }).catch(() => {});
  }

  private stopTimer(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
    this.running = false;
    this.applyScreenAwake(false);
  }

  private selectPreset(idx: number): void {
    this.stopTimer();
    this.presetIdx = idx;
    this.customMinutes = PRESET_MINUTES[idx];
    this.totalSeconds = this.customMinutes * 60;
    this.remainSeconds = this.totalSeconds;
  }

  private adjustMinutes(delta: number): void {
    if (this.running) {
      return;
    }
    const next = Math.max(5, Math.min(120, this.customMinutes + delta));
    this.customMinutes = next;
    this.totalSeconds = next * 60;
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
    if (this.keepAwake) {
      this.applyScreenAwake(true);
    }
    this.timerId = setInterval(() => {
      if (this.remainSeconds > 1) {
        this.remainSeconds -= 1;
      } else {
        this.remainSeconds = 0;
        const completedMins = Math.max(1, Math.round(this.totalSeconds / 60));
        this.stopTimer();
        if (this.presetIdx !== 3) {
          AppState.recordFocusSession(completedMins);
        }
        try {
          this.getUIContext().getPromptAction().showToast({
            message: this.presetIdx === 3 ? '休息结束，准备开始下一轮专注！' : `专注 ${completedMins} 分钟完成，已计入今日自习统计！`,
            duration: 3000
          });
        } catch (_e) { /* ignore */ }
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
      Stack({ alignContent: Alignment.Top }) {
        AtmosphereBackdrop()

        Column() {
          ImmersiveTopBar({
            title: '专注自习室',
            onBack: () => { this.pathStack.pop(); }
          })

          Scroll() {
          Column({ space: 14 }) {
            // 今日 & 累计自习统计液态玻璃条
            LiquidGlassCard({ cardRadius: 20, cardPadding: 14, variant: 'thin' }) {
              Row({ space: 10 }) {
                Column() {
                  Image($r('app.media.tj_focus')).width(24).height(24)
                }
                .width(40)
                .height(40)
                .borderRadius(12)
                .backgroundColor(AppState.isDark ? '#20324E' : '#B8E8F1FC')
                .justifyContent(FlexAlign.Center)

                Column({ space: 2 }) {
                  Text(`今日已专注 ${AppState.focusStats.todayMinutes} 分钟（${AppState.focusStats.todaySessions} 轮）`)
                    .fontSize(13.5)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  Text(`历史累计 ${AppState.focusStats.totalMinutes} 分钟 · ${AppState.focusStats.totalSessions} 轮专注`)
                    .fontSize(11.5)
                    .fontColor($r('app.color.text_secondary'))
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')
            }

            SegmentedPill({
              options: ['25分 番茄', '45分 课堂', '60分 深度', '5分 短休'],
              selectedIndex: this.presetIdx,
              onSelect: (idx: number) => { this.selectPreset(idx); }
            })

            // 环形专注进度表盘
            LiquidGlassCard({ cardRadius: 26, cardPadding: { top: 24, bottom: 24, left: 16, right: 16 } }) {
              Column({ space: 16 }) {
                TextInput({ text: this.taskLabel, placeholder: '设定本轮专注目标（如 高数刷题 / 论文写作）' })
                  .textAlign(TextAlign.Center)
                  .backgroundColor(AppState.isDark ? '#2B1A263C' : '#94FFFFFF')
                  .borderRadius(12)
                  .height(38)
                  .onChange((v: string) => { this.taskLabel = v; })

                Stack({ alignContent: Alignment.Center }) {
                  Progress({ value: this.progressValue(), total: 100, type: ProgressType.Ring })
                    .width(226)
                    .height(226)
                    .color(this.presetIdx === 3 ? $r('app.color.success') : $r('app.color.accent'))
                    .backgroundColor(this.presetIdx === 3
                      ? (AppState.isDark ? '#3322C55E' : '#CBEFD6')
                      : (AppState.isDark ? '#334DA3FF' : '#D2E3F8'))
                    .style({ strokeWidth: 14 })

                  Column({ space: 6 }) {
                    Text(this.clockText())
                      .fontSize(44)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    Text(this.running
                      ? (this.taskLabel.trim() !== '' ? `专注：${this.taskLabel.trim()}` : (this.presetIdx === 3 ? '短暂休息中...' : '沉浸自习中...'))
                      : (this.remainSeconds === 0 ? '本轮已完成' : `${this.customMinutes} 分钟准备就绪`))
                      .fontSize(12.5)
                      .fontColor($r('app.color.text_secondary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                }

                // 时长微调 + 屏幕常亮开关
                Row({ space: 10 }) {
                  GlassIconButton({
                    symbol: $r('sys.symbol.chevron_left'),
                    label: '-5 分',
                    btnHeight: 32,
                    onTap: () => { this.adjustMinutes(-5); }
                  })
                  GlassIconButton({
                    symbol: $r('sys.symbol.chevron_right'),
                    label: '+5 分',
                    btnHeight: 32,
                    onTap: () => { this.adjustMinutes(5); }
                  })
                  Blank()
                  Text('常亮')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                  Toggle({ type: ToggleType.Switch, isOn: this.keepAwake })
                    .selectedColor($r('app.color.accent'))
                    .onChange((v: boolean) => {
                      this.keepAwake = v;
                      if (this.running) {
                        this.applyScreenAwake(v);
                      }
                    })
                }
                .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            }

            Row({ space: 12 }) {
              Button() {
                Row({ space: 8 }) {
                  SymbolGlyph(this.running ? $r('sys.symbol.pause') : $r('sys.symbol.play_fill'))
                    .fontSize(17)
                    .fontColor([Color.White])
                  Text(this.running ? '暂停专注' : '开始专注')
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                }
              }
              .layoutWeight(1.5)
              .height(48)
              .backgroundColor(this.presetIdx === 3
                ? (AppState.isDark ? '#16A34A' : $r('app.color.success'))
                : (AppState.isDark ? '#2563EB' : $r('app.color.accent')))
              .borderRadius(16)
              .shadow({ radius: 14, color: AppState.isDark ? '#4D4DA3FF' : '#330B4EA2', offsetY: 5 })
              .onClick(() => { this.toggleRun(); })

              Button() {
                Row({ space: 6 }) {
                  SymbolGlyph($r('sys.symbol.arrow_clockwise'))
                    .fontSize(16)
                    .fontColor([$r('app.color.text_primary')])
                  Text('重置')
                    .fontSize(14.5)
                    .fontColor($r('app.color.text_primary'))
                }
              }
              .layoutWeight(1)
              .height(48)
              .backgroundColor(AppState.isDark ? '#4214223B' : '#B8FFFFFF')
              .border({ width: 0.8, color: AppState.isDark ? '#38B8D8FF' : '#DDFFFFFF' })
              .borderRadius(16)
              .onClick(() => { this.resetTimer(); })
            }
            .width('100%')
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
