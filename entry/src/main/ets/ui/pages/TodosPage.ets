import { generateId, TodoRecord } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { GlassIconButton, ImmersiveTopBar, MascotEmptyView, SegmentedPill, SheetHeaderBar } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

const DAY_MS: number = 24 * 60 * 60 * 1000;

@Builder
export function TodosPageBuilder() {
  TodosPage()
}

@ComponentV2
export struct TodosPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local filterIdx: number = 0; // 0=待完成, 1=全部, 2=已完成
  @Local showSheet: boolean = false;
  @Local editingId: string = '';
  @Local editTitle: string = '';
  @Local editCourse: string = '';
  @Local editDue: string = '';
  @Local editChannel: string = 'Canvas 作业';
  @Local editPriority: number = 1; // 0=普通, 1=重要, 2=紧急

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
    } catch (_e) { /* ignore */ }
  }

  private filteredList(): TodoRecord[] {
    let base: TodoRecord[];
    if (this.filterIdx === 0) {
      base = AppState.todos.filter((t: TodoRecord) => !t.completed);
    } else if (this.filterIdx === 2) {
      base = AppState.todos.filter((t: TodoRecord) => t.completed);
    } else {
      base = AppState.todos.slice();
    }
    return base.sort((a: TodoRecord, b: TodoRecord) => {
      if (a.completed !== b.completed) {
        return a.completed ? 1 : -1;
      }
      return b.priority - a.priority;
    });
  }

  private openAdd(): void {
    this.editingId = '';
    this.editTitle = '';
    this.editCourse = '';
    this.editDue = '';
    this.editChannel = 'Canvas 作业';
    this.editPriority = 1;
    this.showSheet = true;
  }

  private openEdit(t: TodoRecord): void {
    this.editingId = t.id;
    this.editTitle = t.title;
    this.editCourse = t.courseName;
    this.editDue = t.dueText;
    this.editChannel = t.channel || 'Canvas 作业';
    this.editPriority = t.priority;
    this.showSheet = true;
  }

  private quickDueString(offsetDays: number): string {
    const d = new Date(Date.now() + offsetDays * DAY_MS);
    const mo = (d.getMonth() + 1).toString().padStart(2, '0');
    const da = d.getDate().toString().padStart(2, '0');
    return `${mo}-${da} 23:59`;
  }

  private priorityLabel(p: number): string {
    if (p >= 2) {
      return '紧急';
    }
    if (p === 1) {
      return '重要';
    }
    return '普通';
  }

  @Builder
  todoSheetBuilder() {
    Column({ space: 12 }) {
      SheetHeaderBar({
        title: this.editingId !== '' ? '编辑待办 / 作业' : '新增待办 / 作业',
        icon: $r('app.media.tj_todo'),
        onClose: () => { this.showSheet = false; }
      })

      TextInput({ text: this.editTitle, placeholder: '待办标题（必填）' })
        .onChange((v: string) => { this.editTitle = v; })
      TextInput({ text: this.editCourse, placeholder: '关联课程（可选，如 高等数学）' })
        .onChange((v: string) => { this.editCourse = v; })
      TextInput({ text: this.editDue, placeholder: '截止时间（可选，如 06-20 23:59）' })
        .onChange((v: string) => { this.editDue = v; })

      // 快捷截止日期预设
      Row({ space: 6 }) {
        Text('今天 23:59')
          .fontSize(11.5)
          .fontColor($r('app.color.accent'))
          .backgroundColor($r('app.color.accent_soft'))
          .padding({ left: 9, right: 9, top: 4, bottom: 4 })
          .borderRadius(999)
          .onClick(() => { this.editDue = this.quickDueString(0); })
        Text('明天 23:59')
          .fontSize(11.5)
          .fontColor($r('app.color.accent'))
          .backgroundColor($r('app.color.accent_soft'))
          .padding({ left: 9, right: 9, top: 4, bottom: 4 })
          .borderRadius(999)
          .onClick(() => { this.editDue = this.quickDueString(1); })
        Text('三天后')
          .fontSize(11.5)
          .fontColor($r('app.color.accent'))
          .backgroundColor($r('app.color.accent_soft'))
          .padding({ left: 9, right: 9, top: 4, bottom: 4 })
          .borderRadius(999)
          .onClick(() => { this.editDue = this.quickDueString(3); })
      }
      .width('100%')

      // 优先级选择
      Row({ space: 8 }) {
        ForEach([0, 1, 2], (p: number) => {
          Text(this.priorityLabel(p))
            .fontSize(12)
            .fontWeight(this.editPriority === p ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.editPriority === p ? Color.White : $r('app.color.text_primary'))
            .backgroundColor(
              this.editPriority === p
                ? (p === 2 ? $r('app.color.danger') : (p === 1 ? $r('app.color.warning') : (AppState.isDark ? '#2563EB' : $r('app.color.accent'))))
                : $r('app.color.inner_bg')
            )
            .textAlign(TextAlign.Center)
            .layoutWeight(1)
            .height(34)
            .borderRadius(10)
            .onClick(() => { this.editPriority = p; })
        }, (p: number) => `pr_${p}`)
      }
      .width('100%')

      // 分类标签
      Row({ space: 6 }) {
        ForEach(['Canvas 作业', '实验报告', '校园事务', '个人计划'], (ch: string) => {
          Text(ch)
            .fontSize(11.5)
            .fontColor(this.editChannel === ch ? Color.White : $r('app.color.text_primary'))
            .backgroundColor(this.editChannel === ch
              ? (AppState.isDark ? '#2563EB' : $r('app.color.accent'))
              : $r('app.color.inner_bg'))
            .padding({ left: 9, right: 9, top: 5, bottom: 5 })
            .borderRadius(999)
            .onClick(() => { this.editChannel = ch; })
        }, (ch: string) => `tch_${ch}`)
      }
      .width('100%')

      Button(this.editingId !== '' ? '保存修改' : '添加待办')
        .width('100%')
        .height(44)
        .fontColor(Color.White)
        .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
        .onClick(() => {
          if (this.editTitle.trim() === '') {
            this.toast('请填写待办标题');
            return;
          }
          const existing = this.editingId !== ''
            ? AppState.todos.find((x: TodoRecord) => x.id === this.editingId)
            : undefined;
          AppState.upsertTodo({
            id: this.editingId !== '' ? this.editingId : generateId('td'),
            title: this.editTitle.trim(),
            courseName: this.editCourse.trim(),
            dueText: this.editDue.trim(),
            dueStampMs: existing ? existing.dueStampMs : 0,
            channel: this.editChannel,
            priority: this.editPriority,
            completed: existing ? existing.completed : false
          });
          this.showSheet = false;
          this.toast(this.editingId !== '' ? '已更新待办' : '已添加到待办清单');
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
            title: '待办与作业',
            rightSymbol: $r('sys.symbol.plus'),
            onBack: () => { this.pathStack.pop(); },
            onRightTap: () => { this.openAdd(); }
          })

          Scroll() {
          Column({ space: 12 }) {
            // 顶部快捷操作栏
            Row({ space: 8 }) {
              GlassIconButton({
                symbol: $r('sys.symbol.plus'),
                label: '新建待办',
                tint: Color.White,
                bgColor: $r('app.color.accent'),
                btnHeight: 38,
                onTap: () => { this.openAdd(); }
              })
              Blank()
              if (AppState.todos.some((t: TodoRecord) => t.completed)) {
                GlassIconButton({
                  symbol: $r('sys.symbol.trash'),
                  label: '清理已完成',
                  tint: $r('app.color.danger'),
                  bgColor: $r('app.color.danger_soft'),
                  btnHeight: 38,
                  onTap: () => {
                    const n = AppState.clearCompletedTodos();
                    this.toast(`已清理 ${n} 项已完成待办`);
                  }
                })
              }
            }
            .width('100%')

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
              LiquidGlassCard({ cardRadius: 22, cardPadding: 20 }) {
                MascotEmptyView({
                  message: this.filterIdx === 2 ? '还没有已完成的待办，加油完成一项吧~' : '今日无事一身轻~'
                })
              }
            } else {
              ForEach(this.filteredList(), (t: TodoRecord) => {
                LiquidGlassCard({
                  cardRadius: 18,
                  cardPadding: 12,
                  interactive: true,
                  onCardClick: () => { this.openEdit(t); }
                }) {
                  Row({ space: 10 }) {
                    Checkbox()
                      .select(t.completed)
                      .selectedColor($r('app.color.accent'))
                      .onChange(() => {
                        AppState.toggleTodo(t.id);
                      })

                    Column({ space: 4 }) {
                      Row({ space: 6 }) {
                        Text(t.title)
                          .fontSize(15)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(t.completed ? $r('app.color.text_secondary') : $r('app.color.text_primary'))
                          .decoration({ type: t.completed ? TextDecorationType.LineThrough : TextDecorationType.None })
                          .layoutWeight(1)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                        if (t.priority >= 1 && !t.completed) {
                          Text(this.priorityLabel(t.priority))
                            .fontSize(10)
                            .fontWeight(FontWeight.Bold)
                            .fontColor(t.priority >= 2 ? $r('app.color.danger') : $r('app.color.warning'))
                            .backgroundColor(t.priority >= 2 ? $r('app.color.danger_soft') : $r('app.color.warning_soft'))
                            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                            .borderRadius(6)
                        }
                      }
                      .width('100%')

                      Text(`${t.courseName ? t.courseName + ' · ' : ''}${t.dueText ? '截止 ' + t.dueText + ' · ' : ''}${t.channel}`)
                        .fontSize(11.5)
                        .fontColor($r('app.color.text_secondary'))
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    GlassIconButton({
                      symbol: $r('sys.symbol.trash'),
                      tint: $r('app.color.danger'),
                      bgColor: $r('app.color.danger_soft'),
                      btnHeight: 32,
                      onTap: () => {
                        AppState.deleteTodo(t.id);
                      }
                    })
                  }
                  .width('100%')
                }
              }, (t: TodoRecord) => `td_${t.id}_${t.completed}_${t.priority}_${t.title}`)
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: AppState.bottomInsetVp + 28 })
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
        .bindSheet($$this.showSheet, this.todoSheetBuilder(), {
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
