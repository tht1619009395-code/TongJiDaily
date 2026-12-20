import { ExamRecord, generateId, WebPageParam } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import { parseTimeTextToRange } from '../../core/tongji/TongjiScheduleParser';
import { MascotEmptyView } from '../components/CommonWidgets';

const DAY_MS: number = 24 * 60 * 60 * 1000;

@Builder
export function ExamsPageBuilder() {
  ExamsPage()
}

@ComponentV2
export struct ExamsPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local showSheet: boolean = false;
  @Local editingId: string = '';
  @Local editSubject: string = '';
  @Local editLocation: string = '';
  @Local editTimeText: string = '';
  @Local editType: string = '期末考试';

  private toast(msg: string): void {
    this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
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
    return days > 0 ? `剩 ${days} 天 ${hours} 时` : `剩 ${hours} 小时`;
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
      Text(this.editingId !== '' ? '编辑考试' : '新增考试')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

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
            .backgroundColor(this.editType === tp ? $r('app.color.accent') : $r('app.color.inner_bg'))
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
          .backgroundColor($r('app.color.accent'))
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
      Scroll() {
        Column({ space: 12 }) {
          Row({ space: 10 }) {
            Button('手动添加考试')
              .layoutWeight(1)
              .height(40)
              .fontSize(13)
              .fontColor(Color.White)
              .backgroundColor($r('app.color.accent'))
              .onClick(() => { this.openAdd(); })
            Button('1系统查考场')
              .layoutWeight(1)
              .height(40)
              .fontSize(13)
              .fontColor($r('app.color.accent'))
              .backgroundColor($r('app.color.accent_soft'))
              .onClick(() => {
                const p: WebPageParam = { title: '1系统考试查询', url: 'https://1.tongji.edu.cn' };
                this.pathStack.pushPath({ name: 'CampusWeb', param: p });
              })
          }
          .width('100%')

          if (AppState.exams.length === 0) {
            Column() {
              MascotEmptyView({ message: '锵锵 最近——没·考·试！' })
            }
            .width('100%')
            .padding(24)
            .borderRadius(20)
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.7, color: $r('app.color.card_border') })
          } else {
            ForEach(AppState.exams, (ex: ExamRecord) => {
              Row({ space: 12 }) {
                Column()
                  .width(4)
                  .height(46)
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
                      .backgroundColor($r('app.color.inner_bg'))
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .borderRadius(6)
                  }
                  .width('100%')

                  Text(`${ex.timeText} · ${ex.location || '考场待定'}`)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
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
              .padding(14)
              .borderRadius(16)
              .backgroundColor($r('app.color.card_bg'))
              .border({ width: 0.7, color: $r('app.color.card_border') })
              .onClick(() => { this.openEdit(ex); })
            }, (ex: ExamRecord) => `ex_${ex.id}_${ex.startStampMs}`)
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 28 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
      .scrollBar(BarState.Off)
      .bindSheet($$this.showSheet, this.examSheetBuilder(), {
        height: SheetSize.FIT_CONTENT,
        dragBar: true,
        backgroundColor: $r('app.color.card_bg')
      })
    }
    .title('考试信息')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
