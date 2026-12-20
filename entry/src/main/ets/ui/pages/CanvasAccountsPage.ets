import { pasteboard } from '@kit.BasicServicesKit';
import {
  CanvasAccountFull,
  CanvasAccountMeta,
  CanvasHistoryRecord,
  generateId
} from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import {
  exportBatchTjJson,
  normalizeCanvasCookie,
  parseBatchTjAccounts,
  verifyCanvasCookie
} from '../../core/canvas/CanvasClient';
import { MascotEmptyView, SectionTitleBar } from '../components/CommonWidgets';

@Builder
export function CanvasAccountsPageBuilder() {
  CanvasAccountsPage()
}

@ComponentV2
export struct CanvasAccountsPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local showAddSheet: boolean = false;
  @Local showImportSheet: boolean = false;
  @Local showHistorySheet: boolean = false;
  @Local addName: string = '';
  @Local addGroup: string = '默认分组';
  @Local addCookie: string = '';
  @Local importRaw: string = '';
  @Local verifyingId: string = '';

  private toast(msg: string): void {
    this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
  }

  private selectedCount(): number {
    return AppState.canvasAccounts.filter((a: CanvasAccountMeta) => a.selected).length;
  }

  private async copyExportJson(): Promise<void> {
    const full = AppState.getFullCanvasAccounts(false);
    if (full.length === 0) {
      this.toast('当前没有可导出的账号');
      return;
    }
    const json = exportBatchTjJson(full);
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, json);
      await pasteboard.getSystemPasteboard().setData(data);
      this.toast(`已复制 ${full.length} 个账号的 BatchTJ JSON`);
    } catch (_e) {
      this.toast('复制失败，请稍后重试');
    }
  }

  private async verifyAccount(meta: CanvasAccountMeta): Promise<void> {
    if (this.verifyingId !== '') {
      return;
    }
    const full = AppState.getFullCanvasAccounts(false).find((a: CanvasAccountFull) => a.id === meta.id);
    if (!full) {
      this.toast('未找到该账号的加密令牌');
      return;
    }
    this.verifyingId = meta.id;
    const res = await verifyCanvasCookie(full.accessToken);
    this.verifyingId = '';
    this.toast(`${meta.displayName}：${res.ok ? '有效 - ' : ''}${res.message}`);
  }

  private formatTimestamp(ms: number): string {
    const d = new Date(ms);
    const mo = (d.getMonth() + 1).toString().padStart(2, '0');
    const da = d.getDate().toString().padStart(2, '0');
    const hh = d.getHours().toString().padStart(2, '0');
    const mm = d.getMinutes().toString().padStart(2, '0');
    return `${mo}-${da} ${hh}:${mm}`;
  }

  @Builder
  addSheetBuilder() {
    Column({ space: 12 }) {
      Text('手动添加 Canvas 账号')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')
      Text('令牌将通过 HarmonyOS AssetStoreKit 硬件安全库加密保存，绝不明文落盘。')
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .width('100%')

      TextInput({ text: this.addName, placeholder: '备注名称（如 张三 / 我的主号）' })
        .onChange((v: string) => { this.addName = v; })
      TextInput({ text: this.addGroup, placeholder: '分组名称（如 默认分组）' })
        .onChange((v: string) => { this.addGroup = v; })
      TextArea({ text: this.addCookie, placeholder: '粘贴 _canvas_middle_session=... 或完整 Cookie' })
        .height(92)
        .onChange((v: string) => { this.addCookie = v; })

      Button('加密保存')
        .width('100%')
        .height(44)
        .fontColor(Color.White)
        .backgroundColor($r('app.color.accent'))
        .onClick(() => {
          const token = normalizeCanvasCookie(this.addCookie);
          if (token === '') {
            this.toast('请粘贴有效的 _canvas_middle_session Cookie');
            return;
          }
          AppState.upsertCanvasAccount({
            id: generateId('ca'),
            displayName: this.addName.trim() || `账号 ${AppState.canvasAccounts.length + 1}`,
            groupName: this.addGroup.trim() || '默认分组',
            selected: true,
            pinned: false,
            tokenPreview: token.slice(0, 34),
            accessToken: token
          });
          this.addName = '';
          this.addCookie = '';
          this.showAddSheet = false;
          this.toast('已安全入库');
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 10, bottom: 28 })
  }

  @Builder
  importSheetBuilder() {
    Column({ space: 12 }) {
      Text('粘贴导入 BatchTJ JSON')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')
      Text('兼容 BatchTJ、同济绳网安卓版、BatchTJ Web 导出的 {"users":[...]} 格式，自动按 Token 去重。')
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .width('100%')

      TextArea({ text: this.importRaw, placeholder: '在此粘贴 {"users":[{"displayName":"...","accessToken":"..."}]}' })
        .height(140)
        .onChange((v: string) => { this.importRaw = v; })

      Button('解析并加密导入')
        .width('100%')
        .height(44)
        .fontColor(Color.White)
        .backgroundColor($r('app.color.accent'))
        .onClick(() => {
          const parsed = parseBatchTjAccounts(this.importRaw);
          if (parsed.length === 0) {
            this.toast('未识别到有效账号，请检查粘贴内容');
            return;
          }
          const added = AppState.importCanvasAccounts(parsed);
          this.importRaw = '';
          this.showImportSheet = false;
          this.toast(added > 0 ? `成功导入 ${added} 个新账号` : '所有账号均已存在，未重复导入');
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 10, bottom: 28 })
  }

  @Builder
  historySheetBuilder() {
    Column({ space: 10 }) {
      Row() {
        Text('最近签到记录')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)
        if (AppState.canvasHistory.length > 0) {
          Text('清空')
            .fontSize(13)
            .fontColor($r('app.color.danger'))
            .onClick(() => {
              AppState.clearCanvasHistory();
              this.toast('已清空记录');
            })
        }
      }
      .width('100%')

      if (AppState.canvasHistory.length === 0) {
        MascotEmptyView({ message: '还没有签到记录，扫码点名后会自动保存在这里~' })
      } else {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(AppState.canvasHistory, (rec: CanvasHistoryRecord) => {
              Column({ space: 4 }) {
                Row() {
                  Text(`${rec.successCount}/${rec.totalCount} 成功`)
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(rec.successCount === rec.totalCount ? $r('app.color.success') : $r('app.color.warning'))
                    .layoutWeight(1)
                  Text(this.formatTimestamp(rec.timestampMs))
                    .fontSize(11.5)
                    .fontColor($r('app.color.text_secondary'))
                }
                .width('100%')
                Text(rec.summary)
                  .fontSize(12)
                  .fontColor($r('app.color.text_primary'))
                  .width('100%')
              }
              .width('100%')
              .padding(12)
              .borderRadius(12)
              .backgroundColor($r('app.color.inner_bg'))
            }, (rec: CanvasHistoryRecord) => `ch_${rec.id}`)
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
        Scroll() {
          Column({ space: 12 }) {
            // 顶部快捷操作栏
            Row({ space: 8 }) {
              Button('粘贴导入')
                .fontSize(12.5)
                .fontColor(Color.White)
                .backgroundColor($r('app.color.accent'))
                .layoutWeight(1)
                .height(38)
                .onClick(() => { this.showImportSheet = true; })
              Button('手动添加')
                .fontSize(12.5)
                .fontColor($r('app.color.accent'))
                .backgroundColor($r('app.color.accent_soft'))
                .layoutWeight(1)
                .height(38)
                .onClick(() => { this.showAddSheet = true; })
              Button('复制导出')
                .fontSize(12.5)
                .fontColor($r('app.color.text_primary'))
                .backgroundColor($r('app.color.card_bg'))
                .border({ width: 0.7, color: $r('app.color.card_border') })
                .layoutWeight(1)
                .height(38)
                .onClick(() => { this.copyExportJson(); })
            }
            .width('100%')

            // 全选/全不选 + 历史
            Row({ space: 8 }) {
              Text(`已选 ${this.selectedCount()} / ${AppState.canvasAccounts.length} 个账号`)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .layoutWeight(1)
              Text('全选')
                .fontSize(12.5)
                .fontColor($r('app.color.accent'))
                .onClick(() => { AppState.setAllCanvasSelected(true); })
              Text('全不选')
                .fontSize(12.5)
                .fontColor($r('app.color.text_secondary'))
                .onClick(() => { AppState.setAllCanvasSelected(false); })
              Text('历史')
                .fontSize(12.5)
                .fontColor($r('app.color.accent'))
                .onClick(() => { this.showHistorySheet = true; })
            }
            .width('100%')
            .padding({ left: 4, right: 4 })

            // 账号列表
            Column({ space: 8 }) {
              SectionTitleBar({ title: '本地加密账号池', badge: 'AssetStoreKit' })
              if (AppState.canvasAccounts.length === 0) {
                MascotEmptyView({ message: '还没有 Canvas 账号，点击上方「粘贴导入」或「手动添加」即可开始使用~' })
              } else {
                ForEach(AppState.canvasAccounts, (acc: CanvasAccountMeta) => {
                  Column({ space: 6 }) {
                    Row({ space: 8 }) {
                      Checkbox()
                        .select(acc.selected)
                        .selectedColor($r('app.color.accent'))
                        .onChange(() => {
                          AppState.toggleCanvasSelected(acc.id);
                        })

                      Column({ space: 2 }) {
                        Row({ space: 6 }) {
                          Text(acc.displayName)
                            .fontSize(15)
                            .fontWeight(FontWeight.Bold)
                            .fontColor($r('app.color.text_primary'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                          if (acc.pinned) {
                            Text('置顶')
                              .fontSize(10)
                              .fontColor($r('app.color.accent'))
                              .backgroundColor($r('app.color.accent_soft'))
                              .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                              .borderRadius(6)
                          }
                          Text(acc.groupName)
                            .fontSize(10.5)
                            .fontColor($r('app.color.text_secondary'))
                            .backgroundColor($r('app.color.card_bg'))
                            .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                            .borderRadius(6)
                        }
                        Text(`${acc.tokenPreview}...`)
                          .fontSize(11)
                          .fontColor($r('app.color.text_secondary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                      .layoutWeight(1)
                      .alignItems(HorizontalAlign.Start)
                    }
                    .width('100%')

                    Row({ space: 8 }) {
                      Button(this.verifyingId === acc.id ? '校验中...' : '检验有效')
                        .fontSize(11.5)
                        .height(30)
                        .fontColor($r('app.color.accent'))
                        .backgroundColor($r('app.color.accent_soft'))
                        .onClick(() => { this.verifyAccount(acc); })
                      Button(acc.pinned ? '取消置顶' : '置顶')
                        .fontSize(11.5)
                        .height(30)
                        .fontColor($r('app.color.text_primary'))
                        .backgroundColor($r('app.color.card_bg'))
                        .onClick(() => { AppState.toggleCanvasPinned(acc.id); })
                      Blank()
                      Button('删除')
                        .fontSize(11.5)
                        .height(30)
                        .fontColor($r('app.color.danger'))
                        .backgroundColor($r('app.color.danger_soft'))
                        .onClick(() => {
                          AppState.deleteCanvasAccount(acc.id);
                          this.toast('已移除账号与硬件密钥');
                        })
                    }
                    .width('100%')
                  }
                  .width('100%')
                  .padding(12)
                  .borderRadius(14)
                  .backgroundColor($r('app.color.inner_bg'))
                  .border({ width: 0.6, color: $r('app.color.card_border') })
                }, (acc: CanvasAccountMeta) => `ca_${acc.id}_${acc.selected}_${acc.pinned}_${this.verifyingId === acc.id}`)
              }
            }
            .width('100%')
            .padding(16)
            .borderRadius(20)
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.7, color: $r('app.color.card_border') })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 10, bottom: 24 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)

        // 底部主按钮
        Row() {
          Button(`前往扫码签到（已选 ${this.selectedCount()} 个）`)
            .width('100%')
            .height(48)
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .backgroundColor($r('app.color.accent'))
            .borderRadius(14)
            .onClick(() => {
              if (this.selectedCount() === 0) {
                this.toast('请先勾选至少一个账号');
                return;
              }
              this.pathStack.pushPath({ name: 'CanvasSign' });
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10, bottom: 18 })
        .backgroundColor($r('app.color.card_bg'))
        .border({ width: { top: 0.6 }, color: $r('app.color.card_border') })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
      .bindSheet($$this.showAddSheet, this.addSheetBuilder(), {
        height: SheetSize.FIT_CONTENT,
        dragBar: true,
        backgroundColor: $r('app.color.card_bg')
      })
      .bindSheet($$this.showImportSheet, this.importSheetBuilder(), {
        height: SheetSize.FIT_CONTENT,
        dragBar: true,
        backgroundColor: $r('app.color.card_bg')
      })
      .bindSheet($$this.showHistorySheet, this.historySheetBuilder(), {
        height: SheetSize.LARGE,
        dragBar: true,
        backgroundColor: $r('app.color.card_bg')
      })
    }
    .title('Canvas 批量签到')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
