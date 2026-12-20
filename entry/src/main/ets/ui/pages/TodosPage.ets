import { generateId, TodoRecord } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import { MascotEmptyView, SegmentedPill } from '../components/CommonWidgets';

@Builder
export function TodosPageBuilder() {
  TodosPage()
}

@ComponentV2
export struct TodosPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local filterIdx: number = 0; // 0=待完成, 1=全部, 2=已完成
  @Local showAddSheet: boolean = false;
  @Local editTitle: string = '';
  @Local editCourse: string = '';
  @Local editDue: string = '';
  @Local editChannel: string = 'Canvas 作业';

  private toast(msg: string): void {
    this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
  }

  private filteredList(): TodoRecord[] {
    if (this.filterIdx === 0) {
      return AppState.todos.filter((t: TodoRecord) => !t.completed);
    }
    if (this.filterIdx === 2) {
      return AppState.todos.filter((t: TodoRecord) => t.completed);
    }
    return AppState.todos;
  }

  @Builder
  addTodoSheet() {
    Column({ space: 12 }) {
      Text('新增待办 / 作业')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      TextInput({ text: this.editTitle, placeholder: '待办标题（必填）' })
        .onChange((v: string) => { this.editTitle = v; })
      TextInput({ text: this.editCourse, placeholder: '关联课程（可选，如 高等数学）' })
        .onChange((v: string) => { this.editCourse = v; })
      TextInput({ text: this.editDue, placeholder: '截止时间（可选，如 06-20 23:59）' })
        .onChange((v: string) => { this.editDue = v; })

      Row({ space: 6 }) {
        ForEach(['Canvas 作业', '实验报告', '校园事务', '个人计划'], (ch: string) => {
          Text(ch)
            .fontSize(12)
            .fontColor(this.editChannel === ch ? Color.White : $r('app.color.text_primary'))
            .backgroundColor(this.editChannel === ch ? $r('app.color.accent') : $r('app.color.inner_bg'))
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .borderRadius(999)
            .onClick(() => { this.editChannel = ch; })
        }, (ch: string) => `tch_${ch}`)
      }
      .width('100%')

      Button('添加待办')
        .width('100%')
        .height(44)
        .fontColor(Color.White)
        .backgroundColor($r('app.color.accent'))
        .onClick(() => {
          if (this.editTitle.trim() === '') {
            this.toast('请填写待办标题');
            return;
          }
          AppState.upsertTodo({
            id: generateId('td'),
            title: this.editTitle.trim(),
            courseName: this.editCourse.trim(),
            dueText: this.editDue.trim(),
            dueStampMs: 0,
            channel: this.editChannel,
            priority: 1,
            completed: false
          });
          this.editTitle = '';
          this.editCourse = '';
          this.editDue = '';
          this.showAddSheet = false;
          this.toast('已添加到待办清单');
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 10, bottom: 28 })
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 12 }) {
          SegmentedPill({
            options: [
              `待完成 (${AppState.todos.filter(t => !t.completed).length})`,
              `全部 (${AppState.todos.length})`,
              `已完成 (${AppState.todos.filter(t => t.completed).length})`
            ],
            selectedIndex: this.filterIdx,
            onSelect: (idx: number) => { this.filterIdx = idx; }
          })

          if (this.filteredList().length === 0) {
            Column() {
              MascotEmptyView({
                message: this.filterIdx === 2 ? '还没有已完成的待办，加油完成一项吧~' : '今日无事一身轻~'
              })
            }
            .width('100%')
            .padding(24)
            .borderRadius(20)
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.7, color: $r('app.color.card_border') })
          } else {
            ForEach(this.filteredList(), (t: TodoRecord) => {
              Row({ space: 10 }) {
                Checkbox()
                  .select(t.completed)
                  .selectedColor($r('app.color.accent'))
                  .onChange(() => {
                    AppState.toggleTodo(t.id);
                  })

                Column({ space: 3 }) {
                  Text(t.title)
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(t.completed ? $r('app.color.text_secondary') : $r('app.color.text_primary'))
                    .decoration({ type: t.completed ? TextDecorationType.LineThrough : TextDecorationType.None })
                  Text(`${t.courseName ? t.courseName + ' · ' : ''}${t.dueText ? '截止 ' + t.dueText + ' · ' : ''}${t.channel}`)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Button('删')
                  .fontSize(11.5)
                  .height(30)
                  .fontColor($r('app.color.danger'))
                  .backgroundColor($r('app.color.danger_soft'))
                  .onClick(() => {
                    AppState.deleteTodo(t.id);
                  })
              }
              .width('100%')
              .padding(12)
              .borderRadius(15)
              .backgroundColor($r('app.color.card_bg'))
              .border({ width: 0.7, color: $r('app.color.card_border') })
            }, (t: TodoRecord) => `td_${t.id}_${t.completed}`)
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 28 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
      .scrollBar(BarState.Off)
      .bindSheet($$this.showAddSheet, this.addTodoSheet(), {
        height: SheetSize.FIT_CONTENT,
        dragBar: true,
        backgroundColor: $r('app.color.card_bg')
      })
    }
    .title('待办与作业')
    .menus([
      {
        value: '新增',
        action: () => { this.showAddSheet = true; }
      }
    ])
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
