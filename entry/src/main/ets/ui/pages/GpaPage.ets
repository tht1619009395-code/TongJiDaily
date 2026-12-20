import { generateId, GpaRecord } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import {
  computeTongjiGpa,
  findGradeSpec,
  GpaSummary,
  GradeSpec,
  planRequiredGpa,
  TONGJI_GRADES
} from '../../core/tongji/TongjiGpaEngine';
import { MascotEmptyView, SectionTitleBar } from '../components/CommonWidgets';

@Builder
export function GpaPageBuilder() {
  GpaPage()
}

@ComponentV2
export struct GpaPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local showAddSheet: boolean = false;
  @Local editName: string = '';
  @Local editCredits: string = '3';
  @Local editGradeCode: string = 'A';
  @Local planTargetGpa: string = '4.5';
  @Local planRemainCredits: string = '20';

  private toast(msg: string): void {
    this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
  }

  private summary(): GpaSummary {
    return computeTongjiGpa(AppState.gpaList);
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
  addCourseSheet() {
    Column({ space: 12 }) {
      Text('添加成绩条目')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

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
          .backgroundColor(this.editGradeCode === g.code ? $r('app.color.accent') : $r('app.color.inner_bg'))
          .onClick(() => { this.editGradeCode = g.code; })
        }, (g: GradeSpec) => `gr_${g.code}`)
      }
      .width('100%')

      Button('加入测算')
        .width('100%')
        .height(44)
        .fontColor(Color.White)
        .backgroundColor($r('app.color.accent'))
        .onClick(() => {
          const credits = Number.parseFloat(this.editCredits);
          if (this.editName.trim() === '' || Number.isNaN(credits) || credits <= 0) {
            this.toast('请填写课程名称与大于 0 的学分');
            return;
          }
          AppState.upsertGpa({
            id: generateId('gpa'),
            name: this.editName.trim(),
            credits: credits,
            gradeCode: this.editGradeCode
          });
          this.editName = '';
          this.editCredits = '3';
          this.showAddSheet = false;
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 10, bottom: 28 })
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 14 }) {
          // 顶部同济 5.0 / 4.0 双制总览卡片
          Column({ space: 10 }) {
            Row() {
              Column({ space: 4 }) {
                Text('同济 5.0 制绩点')
                  .fontSize(12)
                  .fontColor('#CCFFFFFF')
                Text(this.summary().gpa5.toFixed(3))
                  .fontSize(34)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Column({ space: 6 }) {
                Text(`4.0 换算：${this.summary().gpa4.toFixed(3)}`)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
                Text(`已计学分：${this.summary().totalCredits.toFixed(1)}`)
                  .fontSize(12)
                  .fontColor('#D9FFFFFF')
              }
              .alignItems(HorizontalAlign.End)
            }
            .width('100%')
          }
          .width('100%')
          .padding(20)
          .borderRadius(22)
          .linearGradient({
            angle: 135,
            colors: [['#1967D2', 0.0], ['#0B4EA2', 1.0]]
          })

          // 目标绩点倒推器
          Column({ space: 10 }) {
            SectionTitleBar({ title: '目标绩点倒推规划', badge: '5.0 制' })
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
              .backgroundColor($r('app.color.accent_soft'))
          }
          .width('100%')
          .padding(16)
          .borderRadius(20)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 0.7, color: $r('app.color.card_border') })

          // 成绩明细列表
          Column({ space: 8 }) {
            SectionTitleBar({ title: '课程成绩明细', badge: `${AppState.gpaList.length} 门` })
            if (AppState.gpaList.length === 0) {
              MascotEmptyView({ message: '点击右上角「添加」录入课程与学分，自动按同济 5.0 规则测算~' })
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

                  Button('删')
                    .fontSize(11.5)
                    .height(30)
                    .fontColor($r('app.color.danger'))
                    .backgroundColor($r('app.color.danger_soft'))
                    .onClick(() => {
                      AppState.deleteGpa(rec.id);
                    })
                }
                .width('100%')
                .padding(12)
                .borderRadius(13)
                .backgroundColor($r('app.color.inner_bg'))
              }, (rec: GpaRecord) => `g_${rec.id}`)
            }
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
      .bindSheet($$this.showAddSheet, this.addCourseSheet(), {
        height: SheetSize.FIT_CONTENT,
        dragBar: true,
        backgroundColor: $r('app.color.card_bg')
      })
    }
    .title('同济绩点测算')
    .menus([
      {
        value: '添加',
        action: () => { this.showAddSheet = true; }
      }
    ])
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
