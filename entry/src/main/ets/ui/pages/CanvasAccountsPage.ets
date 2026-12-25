import { pasteboard } from '@kit.BasicServicesKit';
import {
  CanvasAccountFull,
  CanvasAccountMeta,
  CanvasHistoryRecord,
  generateId,
  WebPageParam
} from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import {
  CANVAS_LOGIN_PROBE_URL,
  exportBatchTjJson,
  normalizeCanvasCookie,
  parseBatchTjAccounts,
  verifyCanvasCookie
} from '../../core/canvas/CanvasClient';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { GlassIconButton, ImmersiveTopBar, MascotEmptyView, SectionTitleBar, SheetHeaderBar } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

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
  @Local editingId: string = '';
  @Local addName: string = '';
  @Local addGroup: string = '默认分组';
  @Local addCookie: string = '';
  @Local importRaw: string = '';
  @Local activeGroup: string = '全部';
  @Local verifyingId: string = '';
  @Local batchVerifying: boolean = false;
  @Local verifyBadges: Record<string, string> = {};

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
    } catch (_e) { /* ignore */ }
  }

  private selectedCount(): number {
    return AppState.canvasAccounts.filter((a: CanvasAccountMeta) => a.selected).length;
  }

  private groupOptions(): string[] {
    const out: string[] = ['全部'];
    for (let i = 0; i < AppState.canvasAccounts.length; i++) {
      const g = AppState.canvasAccounts[i].groupName || '默认分组';
      if (!out.includes(g)) {
        out.push(g);
      }
    }
    return out;
  }

  private visibleAccounts(): CanvasAccountMeta[] {
    if (this.activeGroup === '全部') {
      return AppState.canvasAccounts;
    }
    return AppState.canvasAccounts.filter((a: CanvasAccountMeta) => (a.groupName || '默认分组') === this.activeGroup);
  }

  private openAddSheet(): void {
    this.editingId = '';
    this.addName = '';
    this.addGroup = this.activeGroup === '全部' ? '默认分组' : this.activeGroup;
    this.addCookie = '';
    this.showAddSheet = true;
  }

  private openEditSheet(meta: CanvasAccountMeta): void {
    const full = AppState.getFullCanvasAccounts(false).find((a: CanvasAccountFull) => a.id === meta.id);
    this.editingId = meta.id;
    this.addName = meta.displayName;
    this.addGroup = meta.groupName || '默认分组';
    this.addCookie = full ? full.accessToken : '';
    this.showAddSheet = true;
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
    if (this.verifyingId !== '' || this.batchVerifying) {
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
    const next: Record<string, string> = {};
    const keys = Object.keys(this.verifyBadges);
    for (let i = 0; i < keys.length; i++) {
      next[keys[i]] = this.verifyBadges[keys[i]];
    }
    next[meta.id] = res.ok ? `有效` : '已失效';
    this.verifyBadges = next;
    this.toast(`${meta.displayName}：${res.ok ? '有效 - ' : ''}${res.message}`);
  }

  private async verifyAllVisible(): Promise<void> {
    if (this.batchVerifying || AppState.canvasAccounts.length === 0) {
      return;
    }
    this.batchVerifying = true;
    const fullList = AppState.getFullCanvasAccounts(false);
    const next: Record<string, string> = {};
    let okCount = 0;
    for (let i = 0; i < fullList.length; i++) {
      const acc = fullList[i];
      const res = await verifyCanvasCookie(acc.accessToken);
      next[acc.id] = res.ok ? '有效' : '已失效';
      if (res.ok) {
        okCount++;
      }
    }
    this.verifyBadges = next;
    this.batchVerifying = false;
    this.toast(`批量校验完成：${okCount}/${fullList.length} 个账号有效`);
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
      SheetHeaderBar({
        title: this.editingId !== '' ? '编辑 Canvas 账号' : '手动添加 Canvas 账号',
        icon: $r('app.media.tj_canvas_sign'),
        onClose: () => { this.showAddSheet = false; }
      })

      Text('令牌通过 HarmonyOS AssetStoreKit 硬件安全库加密保存，绝不明文落盘。')
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .width('100%')

      TextInput({ text: this.addName, placeholder: '备注名称（如 张三 / 我的主号）' })
        .onChange((v: string) => { this.addName = v; })
      TextInput({ text: this.addGroup, placeholder: '分组名称（如 默认分组 / 高数班）' })
        .onChange((v: string) => { this.addGroup = v; })
      TextArea({ text: this.addCookie, placeholder: '粘贴 _canvas_middle_session=... 或完整 Cookie' })
        .height(92)
        .onChange((v: string) => { this.addCookie = v; })

      Button(this.editingId !== '' ? '保存修改' : '加密保存')
        .width('100%')
        .height(44)
        .fontColor(Color.White)
        .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
        .onClick(() => {
          const token = normalizeCanvasCookie(this.addCookie);
          if (token === '') {
            this.toast('请粘贴有效的 _canvas_middle_session Cookie');
            return;
          }
          const existing = this.editingId !== ''
            ? AppState.canvasAccounts.find((x: CanvasAccountMeta) => x.id === this.editingId)
            : undefined;
          AppState.upsertCanvasAccount({
            id: this.editingId !== '' ? this.editingId : generateId('ca'),
            displayName: this.addName.trim() || `账号 ${AppState.canvasAccounts.length + 1}`,
            groupName: this.addGroup.trim() || '默认分组',
            selected: existing ? existing.selected : true,
            pinned: existing ? existing.pinned : false,
            tokenPreview: token.slice(0, 34),
            accessToken: token
          });
          this.addName = '';
          this.addCookie = '';
          this.showAddSheet = false;
          this.toast(this.editingId !== '' ? '已更新账号信息' : '已安全入库');
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 10, bottom: 28 })
  }

  @Builder
  importSheetBuilder() {
    Column({ space: 12 }) {
      SheetHeaderBar({
        title: '粘贴导入 BatchTJ JSON',
        onClose: () => { this.showImportSheet = false; }
      })
      Text('100% 兼容 BatchTJ、同济绳网安卓版、BatchTJ Web 导出的 {"users":[...]} 格式，自动按 Token 去重。')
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
        .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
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
      SheetHeaderBar({
        title: '最近签到记录',
        actionLabel: AppState.canvasHistory.length > 0 ? '清空' : '',
        actionDanger: true,
        onAction: () => {
          AppState.clearCanvasHistory();
          this.toast('已清空记录');
        },
        onClose: () => { this.showHistorySheet = false; }
      })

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
      Stack({ alignContent: Alignment.Top }) {
        AtmosphereBackdrop()

        Column() {
          ImmersiveTopBar({
            title: 'Canvas 批量签到',
            onBack: () => { this.pathStack.pop(); }
          })

          Scroll() {
            Column({ space: 12 }) {
              // 顶部液态玻璃操作矩阵
              LiquidGlassCard({ cardRadius: 22, cardPadding: 14, variant: 'hero' }) {
                Column({ space: 10 }) {
                  Row({ space: 10 }) {
                    Column() {
                      Image($r('app.media.tj_canvas_sign')).width(26).height(26)
                    }
                    .width(42)
                    .height(42)
                    .borderRadius(13)
                    .backgroundColor($r('app.color.card_bg'))
                    .justifyContent(FlexAlign.Center)

                    Column({ space: 2 }) {
                      Text(`已选 ${this.selectedCount()} / ${AppState.canvasAccounts.length} 个签到账号`)
                        .fontSize(15.5)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(Color.White)
                      Text('支持网页登录一键提取 Cookie、BatchTJ JSON 批量导入导出')
                        .fontSize(11.5)
                        .fontColor('#E6FFFFFF')
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)
                  }
                  .width('100%')

                  Row({ space: 7 }) {
                    Row() {
                      GlassIconButton({
                        symbol: $r('sys.symbol.person'),
                        label: '网页登录抓取',
                        tint: AppState.isDark ? Color.White : $r('app.color.accent'),
                        bgColor: AppState.isDark ? '#2563EB' : '#F5FFFFFF',
                        btnHeight: 35,
                        onTap: () => {
                          const p: WebPageParam = {
                            title: '登录获取 Canvas Cookie',
                            url: CANVAS_LOGIN_PROBE_URL,
                            extractMode: 'canvas_cookie'
                          };
                          this.pathStack.pushPath({ name: 'CampusWeb', param: p });
                        }
                      })
                    }

                    Row() {
                      GlassIconButton({
                        symbol: $r('sys.symbol.arrow_down_circle'),
                        label: '粘贴导入',
                        tint: Color.White,
                        bgColor: AppState.isDark ? '#2E60A5FA' : '#33FFFFFF',
                        btnHeight: 35,
                        onTap: () => { this.showImportSheet = true; }
                      })
                    }
                    .bindSheet($$this.showImportSheet, this.importSheetBuilder(), {
                      height: SheetSize.FIT_CONTENT,
                      dragBar: true,
                      showClose: false,
                      backgroundColor: $r('app.color.card_bg')
                    })

                    Row() {
                      GlassIconButton({
                        symbol: $r('sys.symbol.plus'),
                        label: '手动添加',
                        tint: Color.White,
                        bgColor: AppState.isDark ? '#2E60A5FA' : '#33FFFFFF',
                        btnHeight: 35,
                        onTap: () => { this.openAddSheet(); }
                      })
                    }
                    .bindSheet($$this.showAddSheet, this.addSheetBuilder(), {
                      height: SheetSize.FIT_CONTENT,
                      dragBar: true,
                      showClose: false,
                      backgroundColor: $r('app.color.card_bg')
                    })
                  }
                  .width('100%')
                }
                .width('100%')
              }

              // 分组筛选 + 快捷管理条
              if (this.groupOptions().length > 2) {
                Scroll() {
                  Row({ space: 7 }) {
                    ForEach(this.groupOptions(), (grp: string) => {
                      Text(grp)
                        .fontSize(12)
                        .fontWeight(this.activeGroup === grp ? FontWeight.Bold : FontWeight.Medium)
                        .fontColor(this.activeGroup === grp ? Color.White : $r('app.color.text_primary'))
                        .backgroundColor(this.activeGroup === grp ? $r('app.color.accent') : (AppState.isDark ? '#4214223B' : '#99FFFFFF'))
                        .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                        .borderRadius(999)
                        .onClick(() => { this.activeGroup = grp; })
                    }, (grp: string) => `cg_${grp}`)
                  }
                }
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .width('100%')
              }

              Row({ space: 8 }) {
                GlassIconButton({
                  symbol: $r('sys.symbol.checkmark'),
                  label: '全选',
                  btnHeight: 32,
                  onTap: () => { AppState.setAllCanvasSelected(true); }
                })
                GlassIconButton({
                  symbol: $r('sys.symbol.xmark'),
                  label: '全不选',
                  tint: $r('app.color.text_secondary'),
                  bgColor: AppState.isDark ? '#331A263C' : '#94FFFFFF',
                  btnHeight: 32,
                  onTap: () => { AppState.setAllCanvasSelected(false); }
                })
                GlassIconButton({
                  symbol: $r('sys.symbol.arrow_clockwise'),
                  label: this.batchVerifying ? '校验中...' : '全检',
                  btnHeight: 32,
                  onTap: () => { this.verifyAllVisible(); }
                })
                GlassIconButton({
                  symbol: $r('sys.symbol.doc'),
                  label: '导出',
                  tint: $r('app.color.text_primary'),
                  bgColor: AppState.isDark ? '#331A263C' : '#94FFFFFF',
                  btnHeight: 32,
                  onTap: () => { this.copyExportJson(); }
                })
                Blank()
                Row() {
                  GlassIconButton({
                    symbol: $r('sys.symbol.clock'),
                    label: '历史',
                    btnHeight: 32,
                    onTap: () => { this.showHistorySheet = true; }
                  })
                }
                .bindSheet($$this.showHistorySheet, this.historySheetBuilder(), {
                  height: SheetSize.LARGE,
                  dragBar: true,
                  showClose: false,
                  backgroundColor: $r('app.color.card_bg')
                })
              }
              .width('100%')

              // 账号列表
              LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
                Column({ space: 8 }) {
                  SectionTitleBar({
                    title: '本地硬件加密账号池',
                    badge: 'AssetStoreKit',
                    symbol: $r('sys.symbol.lock')
                  })
                  if (this.visibleAccounts().length === 0) {
                    MascotEmptyView({ message: '还没有 Canvas 账号，点击上方「网页登录抓取」或「粘贴导入」即可开始使用~' })
                  } else {
                    ForEach(this.visibleAccounts(), (acc: CanvasAccountMeta) => {
                      Column({ space: 8 }) {
                        Row({ space: 8 }) {
                          Checkbox()
                            .select(acc.selected)
                            .selectedColor($r('app.color.accent'))
                            .onChange(() => {
                              AppState.toggleCanvasSelected(acc.id);
                            })

                          Column({ space: 3 }) {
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
                              if (this.verifyBadges[acc.id]) {
                                Text(this.verifyBadges[acc.id])
                                  .fontSize(10)
                                  .fontWeight(FontWeight.Bold)
                                  .fontColor(this.verifyBadges[acc.id] === '有效' ? $r('app.color.success') : $r('app.color.danger'))
                                  .backgroundColor(this.verifyBadges[acc.id] === '有效' ? $r('app.color.success_soft') : $r('app.color.danger_soft'))
                                  .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                                  .borderRadius(6)
                              }
                            }
                            Text(`${acc.tokenPreview}...`)
                              .fontSize(11)
                              .fontColor($r('app.color.text_secondary'))
                              .maxLines(1)
                              .textOverflow({ overflow: TextOverflow.Ellipsis })
                          }
                          .layoutWeight(1)
                          .alignItems(HorizontalAlign.Start)
                          .onClick(() => { this.openEditSheet(acc); })
                        }
                        .width('100%')

                        Row({ space: 6 }) {
                          GlassIconButton({
                            symbol: $r('sys.symbol.checkmark'),
                            label: this.verifyingId === acc.id ? '校验中' : '验活',
                            btnHeight: 30,
                            onTap: () => { this.verifyAccount(acc); }
                          })
                          GlassIconButton({
                            symbol: acc.pinned ? $r('sys.symbol.pin_fill') : $r('sys.symbol.pin'),
                            label: acc.pinned ? '已置顶' : '置顶',
                            tint: acc.pinned ? $r('app.color.accent') : $r('app.color.text_primary'),
                            bgColor: $r('app.color.card_bg'),
                            btnHeight: 30,
                            onTap: () => { AppState.toggleCanvasPinned(acc.id); }
                          })
                          GlassIconButton({
                            symbol: $r('sys.symbol.square_and_pencil'),
                            label: '编辑',
                            tint: $r('app.color.text_primary'),
                            bgColor: $r('app.color.card_bg'),
                            btnHeight: 30,
                            onTap: () => { this.openEditSheet(acc); }
                          })
                          Blank()
                          GlassIconButton({
                            symbol: $r('sys.symbol.trash'),
                            tint: $r('app.color.danger'),
                            bgColor: $r('app.color.danger_soft'),
                            btnHeight: 30,
                            onTap: () => {
                              AppState.deleteCanvasAccount(acc.id);
                              this.toast('已移除账号与硬件密钥');
                            }
                          })
                        }
                        .width('100%')
                      }
                      .width('100%')
                      .padding(12)
                      .borderRadius(15)
                      .backgroundColor(AppState.isDark ? '#2B1A263C' : '#94FFFFFF')
                      .border({ width: 0.6, color: AppState.isDark ? '#2CB8D8FF' : '#CCFFFFFF' })
                    }, (acc: CanvasAccountMeta) => `ca_${acc.id}_${acc.selected}_${acc.pinned}_${this.verifyingId === acc.id}_${this.verifyBadges[acc.id] ?? ''}`)
                  }
                }
                .width('100%')
              }
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 8, bottom: 24 })
          }
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)

          // 底部液态玻璃扫码主按钮栏
          Row() {
            Button() {
              Row({ space: 8 }) {
                SymbolGlyph($r('sys.symbol.line_viewfinder')).fontSize(19).fontColor([Color.White])
                Text(`前往扫码签到（已选 ${this.selectedCount()} 个）`)
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
              }
            }
            .width('100%')
            .height(48)
            .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
            .borderRadius(16)
            .shadow({ radius: 14, color: AppState.isDark ? '#4D4DA3FF' : '#330B4EA2', offsetY: 5 })
            .onClick(() => {
              if (this.selectedCount() === 0) {
                this.toast('请先勾选至少一个账号');
                return;
              }
              this.pathStack.pushPath({ name: 'CanvasSign' });
            })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 10, bottom: AppState.bottomInsetVp + 10 })
          .backgroundColor(AppState.isDark ? '#80131D30' : '#B8FFFFFF')
          .border({ width: { top: 0.7 }, color: AppState.isDark ? '#2EB8D8FF' : '#DDFFFFFF' })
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
