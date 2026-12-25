import { CourseRecord, generateId, GpaRecord } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import {
  computeTongjiGpa,
  findGradeSpec,
  GpaSummary,
  GradeSpec,
  planRequiredGpa,
  TONGJI_GRADES
} from '../../core/tongji/TongjiGpaEngine';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { GlassIconButton, ImmersiveTopBar, MascotEmptyView, SectionTitleBar, SheetHeaderBar } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

@Builder
export function GpaPageBuilder() {
  GpaPage()
}

@ComponentV2
export struct GpaPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local showSheet: boolean = false;
  @Local editingId: string = '';
  @Local editName: string = '';
  @Local editCredits: string = '3';
  @Local editGradeCode: string = 'A';
  @Local planTargetGpa: string = '4.5';
  @Local planRemainCredits: string = '20';

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
    } catch (_e) { /* ignore */ }
  }

  private summary(): GpaSummary {
    return computeTongjiGpa(AppState.gpaList);
  }

  private countByGrade(code: string): number {
    return AppState.gpaList.filter((g: GpaRecord) => g.gradeCode === code).length;
  }

  private openAdd(): void {
    this.editingId = '';
    this.editName = '';
    this.editCredits = '3';
    this.editGradeCode = 'A';
    this.showSheet = true;
  }

  private openEdit(rec: GpaRecord): void {
    this.editingId = rec.id;
    this.editName = rec.name;
    this.editCredits = `${rec.credits}`;
    this.editGradeCode = rec.gradeCode;
    this.showSheet = true;
  }

  private importFromLocalSchedule(): void {
    if (AppState.courses.length === 0) {
      this.toast('本地课表为空，请先导入或添加课程');
      return;
    }
    const existingNames: Set<string> = new Set(AppState.gpaList.map((g: GpaRecord) => g.name));
    const seenCourse: Set<string> = new Set();
    let added = 0;
    for (let i = 0; i < AppState.courses.length; i++) {
      const c: CourseRecord = AppState.courses[i];
      if (existingNames.has(c.name) || seenCourse.has(c.name)) {
        continue;
      }
      seenCourse.add(c.name);
      const parsedCredits = Number.parseFloat(c.credits);
      AppState.upsertGpa({
        id: generateId('gpa'),
        name: c.name,
        credits: (!Number.isNaN(parsedCredits) && parsedCredits > 0) ? parsedCredits : 2.0,
        gradeCode: 'A'
      });
      added++;
    }
    this.toast(added > 0 ? `已从本地课表导入 ${added} 门课程（默认优，点击条目可调整成绩）` : '课表中的课程已全部在列表中');
  }

  private planResultText(): string {
    const s = this.summary();
    const target = Number.parseFloat(this.planTargetGpa);
    const remain = Number.parseFloat(this.planRemainCredits);
    if (Number.isNaN(target) || Number.isNaN(remain) || remain <= 0) {
      return '请输入有效的目标绩点与剩余学分';
    }
    const req = planRequiredGpa(s.totalCredits, s.gpa5, remain, target);
    if (req <= 0) {
      return '当前绩点已达标，稳住即可达成目标！';
    }
    if (req > 5.0) {
      return `后续平均需 ${req.toFixed(2)}（超过同济 5.0 上限，建议适度调低目标或增加学分）`;
    }
    return `后续 ${remain} 学分平均需达到 ${req.toFixed(2)} / 5.00`;
  }

  @Builder
  courseSheetBuilder() {
    Column({ space: 12 }) {
      SheetHeaderBar({
        title: this.editingId !== '' ? '编辑成绩条目' : '添加成绩条目',
        icon: $r('app.media.tj_gpa'),
        onClose: () => { this.showSheet = false; }
      })

      TextInput({ text: this.editName, placeholder: '课程名称（如 高等数学上）' })
        .onChange((v: string) => { this.editName = v; })

      TextInput({ text: this.editCredits, placeholder: '学分（如 4.0）' })
        .type(InputType.NUMBER_DECIMAL)
        .onChange((v: string) => { this.editCredits = v; })

      Text('同济五级制成绩')
        .fontSize(12.5)
        .fontColor($r('app.color.text_secondary'))
        .width('100%')

      Column({ space: 6 }) {
        ForEach(TONGJI_GRADES, (g: GradeSpec) => {
          Row() {
            Text(g.label)
              .fontSize(14)
              .fontWeight(this.editGradeCode === g.code ? FontWeight.Bold : FontWeight.Medium)
              .fontColor(this.editGradeCode === g.code ? Color.White : $r('app.color.text_primary'))
              .layoutWeight(1)
            Text(`5.0制 ${g.gpa5.toFixed(1)} · 4.0制 ${g.gpa4.toFixed(1)}`)
              .fontSize(12)
              .fontColor(this.editGradeCode === g.code ? '#E6FFFFFF' : $r('app.color.text_secondary'))
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .borderRadius(12)
          .backgroundColor(this.editGradeCode === g.code
            ? (AppState.isDark ? '#2563EB' : $r('app.color.accent'))
            : $r('app.color.inner_bg'))
          .onClick(() => { this.editGradeCode = g.code; })
        }, (g: GradeSpec) => `gr_${g.code}`)
      }
      .width('100%')

      Button(this.editingId !== '' ? '保存修改' : '加入测算')
        .width('100%')
        .height(44)
        .fontColor(Color.White)
        .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
        .onClick(() => {
          const credits = Number.parseFloat(this.editCredits);
          if (this.editName.trim() === '' || Number.isNaN(credits) || credits <= 0) {
            this.toast('请填写课程名称与大于 0 的学分');
            return;
          }
          AppState.upsertGpa({
            id: this.editingId !== '' ? this.editingId : generateId('gpa'),
            name: this.editName.trim(),
            credits: credits,
            gradeCode: this.editGradeCode
          });
          this.showSheet = false;
        })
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
            title: '同济绩点测算',
            rightSymbol: $r('sys.symbol.plus'),
            onBack: () => { this.pathStack.pop(); },
            onRightTap: () => { this.openAdd(); }
          })

          Scroll() {
          Column({ space: 14 }) {
            // 顶部同济 5.0 / 4.0 双制液态玻璃英雄卡
            LiquidGlassCard({ cardRadius: 24, cardPadding: 20, variant: 'hero' }) {
              Column({ space: 12 }) {
                Row() {
                  Column({ space: 4 }) {
                    Text('同济 5.0 制加权绩点')
                      .fontSize(12)
                      .fontColor('#D9FFFFFF')
                    Text(this.summary().gpa5.toFixed(3))
                      .fontSize(36)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)

                  Column({ space: 6 }) {
                    Text(`4.0 换算：${this.summary().gpa4.toFixed(3)}`)
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                    Text(`已计学分：${this.summary().totalCredits.toFixed(1)} · ${AppState.gpaList.length} 门`)
                      .fontSize(11.5)
                      .fontColor('#E6FFFFFF')
                  }
                  .alignItems(HorizontalAlign.End)
                }
                .width('100%')

                // 成绩等级分布条
                Row({ space: 6 }) {
                  ForEach(TONGJI_GRADES, (g: GradeSpec) => {
                    Text(`${g.label.slice(0, 1)} ${this.countByGrade(g.code)}`)
                      .fontSize(11)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(Color.White)
                      .backgroundColor('#2EFFFFFF')
                      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                      .borderRadius(999)
                  }, (g: GradeSpec) => `dist_${g.code}`)
                }
                .width('100%')

                Row({ space: 8 }) {
                  GlassIconButton({
                    symbol: $r('sys.symbol.plus'),
                    label: '添加课程',
                    tint: AppState.isDark ? Color.White : $r('app.color.accent'),
                    bgColor: AppState.isDark ? '#2563EB' : '#F2FFFFFF',
                    btnHeight: 36,
                    onTap: () => { this.openAdd(); }
                  })
                  GlassIconButton({
                    symbol: $r('sys.symbol.arrow_down_circle'),
                    label: '从课表导入',
                    tint: Color.White,
                    bgColor: AppState.isDark ? '#2E60A5FA' : '#33FFFFFF',
                    btnHeight: 36,
                    onTap: () => { this.importFromLocalSchedule(); }
                  })
                }
                .width('100%')
              }
              .width('100%')
            }

            // 目标绩点倒推器
            LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
              Column({ space: 10 }) {
                SectionTitleBar({ title: '目标绩点倒推规划', badge: '5.0 制', symbol: $r('sys.symbol.graduationcap') })

                Row({ space: 6 }) {
                  ForEach(['4.8', '4.5', '4.2', '4.0'], (preset: string) => {
                    Text(`目标 ${preset}`)
                      .fontSize(11.5)
                      .fontColor(this.planTargetGpa === preset ? Color.White : $r('app.color.accent'))
                      .backgroundColor(this.planTargetGpa === preset ? $r('app.color.accent') : $r('app.color.accent_soft'))
                      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                      .borderRadius(999)
                      .onClick(() => { this.planTargetGpa = preset; })
                  }, (preset: string) => `gp_${preset}`)
                }
                .width('100%')

                Row({ space: 10 }) {
                  Column({ space: 4 }) {
                    Text('目标总绩点')
                      .fontSize(11.5)
                      .fontColor($r('app.color.text_secondary'))
                    TextInput({ text: this.planTargetGpa, placeholder: '4.5' })
                      .type(InputType.NUMBER_DECIMAL)
                      .onChange((v: string) => { this.planTargetGpa = v; })
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)

                  Column({ space: 4 }) {
                    Text('后续拟修学分')
                      .fontSize(11.5)
                      .fontColor($r('app.color.text_secondary'))
                    TextInput({ text: this.planRemainCredits, placeholder: '20' })
                      .type(InputType.NUMBER_DECIMAL)
                      .onChange((v: string) => { this.planRemainCredits = v; })
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')

                Text(this.planResultText())
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.accent'))
                  .width('100%')
                  .padding(11)
                  .borderRadius(12)
                  .backgroundColor(AppState.isDark ? '#334DA3FF' : '#BFE8F1FC')
              }
              .width('100%')
            }

            // 成绩明细列表
            LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
              Column({ space: 8 }) {
                SectionTitleBar({ title: '课程成绩明细', badge: `${AppState.gpaList.length} 门 · 点按编辑`, symbol: $r('sys.symbol.book') })
                if (AppState.gpaList.length === 0) {
                  MascotEmptyView({ message: '点击上方「添加课程」或「从课表导入」，自动按同济 5.0 规则测算~' })
                } else {
                  ForEach(AppState.gpaList, (rec: GpaRecord) => {
                    Row({ space: 10 }) {
                      Column({ space: 2 }) {
                        Text(rec.name)
                          .fontSize(14.5)
                          .fontWeight(FontWeight.Bold)
                          .fontColor($r('app.color.text_primary'))
                        Text(`${rec.credits} 学分 · ${findGradeSpec(rec.gradeCode).label}`)
                          .fontSize(12)
                          .fontColor($r('app.color.text_secondary'))
                      }
                      .layoutWeight(1)
                      .alignItems(HorizontalAlign.Start)

                      Text(findGradeSpec(rec.gradeCode).gpa5.toFixed(1))
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.accent'))
                        .backgroundColor($r('app.color.accent_soft'))
                        .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                        .borderRadius(10)

                      GlassIconButton({
                        symbol: $r('sys.symbol.trash'),
                        tint: $r('app.color.danger'),
                        bgColor: $r('app.color.danger_soft'),
                        btnHeight: 32,
                        onTap: () => {
                          AppState.deleteGpa(rec.id);
                        }
                      })
                    }
                    .width('100%')
                    .padding(12)
                    .borderRadius(13)
                    .backgroundColor(AppState.isDark ? '#2B1A263C' : '#94FFFFFF')
                    .onClick(() => { this.openEdit(rec); })
                  }, (rec: GpaRecord) => `g_${rec.id}_${rec.gradeCode}_${rec.credits}`)
                }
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
        .bindSheet($$this.showSheet, this.courseSheetBuilder(), {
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
