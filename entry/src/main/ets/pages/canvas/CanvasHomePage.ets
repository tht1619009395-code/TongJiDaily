import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { hostContext } from '../../constants/BasicConstants';
import BackgroundImage, { presetColor } from '../../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../../view/NavWallpaperBackdrop';
import canvasAccountStore, { CANVAS_STORE_UPDATED_EVENT } from '../../utils/canvas/CanvasAccountStore';
import {
  exportCurrentStoreWithStats,
  formatImportSummaryText,
  importJsonIntoStore
} from '../../utils/canvas/CanvasAccountTransfer';
import {
  CanvasAccount,
  CanvasCourseGroup,
  CanvasSignInParams
} from '../../utils/canvas/CanvasModels';
import {
  buildWebShareUrl,
  maskCookieValue,
  normalizeCanvasCookie,
  validateCanvasQrUrl
} from '../../utils/canvas/CanvasSessionCookie';
import { verifyCanvasCookie } from '../../utils/canvas/CanvasSignInClient';

@Builder
export function CanvasHomeBuilder(_name: string, _param?: Object) {
  CanvasHomePage();
}

@Component
struct CanvasHomePage {
  pathStack: NavPathStack = new NavPathStack();
  @State accounts: CanvasAccount[] = [];
  @State courses: CanvasCourseGroup[] = [];
  @State selectedIds: string[] = [];
  @State allExpanded: boolean = true;

  // 手动添加 Cookie 弹窗状态
  @State showManualAddSheet: boolean = false;
  @State manualCookieInput: string = '';
  @State manualNameInput: string = '';
  @State manualVerifying: boolean = false;
  @State manualHint: string = '';

  // 手动输入/粘贴签到链接弹窗状态
  @State showManualUrlSheet: boolean = false;
  @State manualUrlInput: string = '';

  // 课程分组编辑弹窗状态
  @State showCourseSheet: boolean = false;
  @State editingCourseId: string = '';
  @State courseNameInput: string = '';
  @State courseMemberSelection: string[] = [];

  // 账号详情/编辑弹窗状态
  @State showAccountSheet: boolean = false;
  @State editingAccount: CanvasAccount | null = null;
  @State editingAccountName: string = '';
  @State editingAccountCookie: string = '';
  @State revealCookie: boolean = false;
  @State verifyingAccount: boolean = false;

  private storeListener: (() => void) | null = null;

  /** 深色模式下提亮同济蓝用于文字与链接，确保高对比度清晰可读 */
  private readableAccent(): string {
    if (BackgroundImage.darkMode && BackgroundImage.themeColor === 0) {
      return '#5CA4FF';
    }
    return presetColor[BackgroundImage.themeColor].accentColor;
  }

  private primaryButtonBg(): string {
    if (BackgroundImage.darkMode && BackgroundImage.themeColor === 0) {
      return '#1C6CE0';
    }
    return presetColor[BackgroundImage.themeColor].accentColor;
  }

  private avatarInitial(name: string): string {
    const trimmed = name.trim();
    if (trimmed === '') {
      return '?';
    }
    return trimmed.substring(0, 1).toUpperCase();
  }

  private refreshData(): void {
    this.accounts = canvasAccountStore.listAccounts();
    this.courses = canvasAccountStore.listCourses();
    this.selectedIds = canvasAccountStore.getSelectedIds();
  }

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
    } catch (_e) {
      // ignore
    }
  }

  private async copyText(text: string, tip: string): Promise<void> {
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
      this.toast(tip);
    } catch (error) {
      const err = error as BusinessError;
      this.toast(`复制失败：${err.message ?? err.code}`);
    }
  }

  /** 直接通过 HarmonyOS PasteButton 安全控件读取系统剪贴板并一步完成导入（无二级菜单） */
  private async handleDirectClipboardImport(result: PasteButtonOnClickResult): Promise<void> {
    if (result !== PasteButtonOnClickResult.SUCCESS) {
      this.toast('未获得剪贴板读取授权，请重试');
      return;
    }
    try {
      const data = await pasteboard.getSystemPasteboard().getData();
      const text = (data.getPrimaryText() ?? '').trim();
      if (text === '') {
        this.toast('剪贴板为空，请先复制导出的 JSON 内容');
        return;
      }
      const summary = importJsonIntoStore(text);
      if (summary.errorMessage !== '') {
        this.toast(summary.errorMessage);
        return;
      }
      this.refreshData();
      this.toast(formatImportSummaryText(summary));
    } catch (error) {
      const err = error as BusinessError;
      this.toast(`剪贴板导入失败：${err.message ?? err.code}`);
    }
  }

  private exportToClipboard(): void {
    const stats = exportCurrentStoreWithStats();
    if (stats.accountCount === 0) {
      this.toast('暂无包含有效 Cookie 的账号可导出');
      return;
    }
    this.copyText(
      stats.json,
      `已导出 ${stats.accountCount} 个账号${stats.courseCount > 0 ? `、${stats.courseCount} 个课程分组` : ''}到剪贴板`
    );
  }

  private async startQrScanAndSign(): Promise<void> {
    if (this.selectedIds.length === 0) {
      this.toast('请先勾选至少一个要签到的 Canvas 账号');
      return;
    }
    const options: scanBarcode.ScanOptions = {
      scanTypes: [
        scanCore.ScanType.QR_CODE,
        scanCore.ScanType.AZTEC_CODE,
        scanCore.ScanType.DATAMATRIX_CODE
      ],
      enableMultiMode: false,
      enableAlbum: true
    };
    try {
      const result: scanBarcode.ScanResult = await scanBarcode.startScanForResult(hostContext(), options);
      const scanned = (result.originalValue ?? '').trim();
      if (scanned === '') {
        return;
      }
      this.launchBatchSignWithUrl(scanned);
    } catch (error) {
      const err = error as BusinessError;
      if (err.code !== 1000500002) {
        this.toast(`扫码未完成：${err.message ?? err.code}`);
      }
    }
  }

  private launchBatchSignWithUrl(rawUrl: string): void {
    if (this.selectedIds.length === 0) {
      this.toast('请先勾选至少一个 Canvas 账号');
      return;
    }
    const check = validateCanvasQrUrl(rawUrl);
    if (!check.valid) {
      this.toast(check.errorMessage);
      return;
    }
    const params: CanvasSignInParams = {
      url: check.normalizedUrl,
      accountIds: this.selectedIds.slice()
    };
    this.pathStack.pushPath({ name: 'CanvasBatchSign', param: params });
  }

  private async handleManualAddSave(): Promise<void> {
    const normalized = normalizeCanvasCookie(this.manualCookieInput);
    if (normalized === '') {
      this.manualHint = '无法识别有效的 _canvas_middle_session，请检查粘贴内容';
      return;
    }
    this.manualVerifying = true;
    this.manualHint = '正在连接 Canvas 验证身份...';
    const verify = await verifyCanvasCookie(normalized);
    this.manualVerifying = false;

    if (verify.valid) {
      const finalName = this.manualNameInput.trim() !== '' ? this.manualNameInput.trim() : verify.displayName;
      canvasAccountStore.addOrUpdateAccount(finalName, normalized, verify.studentId, true);
      this.refreshData();
      this.showManualAddSheet = false;
      this.manualCookieInput = '';
      this.manualNameInput = '';
      this.manualHint = '';
      this.toast(`已添加并验证：${finalName}`);
    } else {
      this.manualHint = verify.message;
    }
  }

  private handleManualAddForceSave(): void {
    const normalized = normalizeCanvasCookie(this.manualCookieInput);
    if (normalized === '') {
      this.manualHint = '无法识别有效的 _canvas_middle_session';
      return;
    }
    const finalName = this.manualNameInput.trim() !== '' ? this.manualNameInput.trim() : `Canvas账号(${this.accounts.length + 1})`;
    canvasAccountStore.addOrUpdateAccount(finalName, normalized, '', false);
    this.refreshData();
    this.showManualAddSheet = false;
    this.manualCookieInput = '';
    this.manualNameInput = '';
    this.manualHint = '';
    this.toast(`已离线保存：${finalName}`);
  }

  private openCreateCourseSheet(): void {
    this.editingCourseId = '';
    this.courseNameInput = '';
    this.courseMemberSelection = this.selectedIds.slice();
    this.showCourseSheet = true;
  }

  private openEditCourseSheet(course: CanvasCourseGroup): void {
    this.editingCourseId = course.id;
    this.courseNameInput = course.name;
    this.courseMemberSelection = course.memberIds.slice();
    this.showCourseSheet = true;
  }

  private openAccountDetail(account: CanvasAccount): void {
    this.editingAccount = account;
    this.editingAccountName = account.displayName;
    this.editingAccountCookie = canvasAccountStore.getCookie(account.id);
    this.revealCookie = false;
    this.verifyingAccount = false;
    this.showAccountSheet = true;
  }

  @Builder
  QuickToolButton(label: string, icon: Resource, onTap: () => void) {
    Row({ space: 6 }) {
      Image(icon)
        .width(16)
        .height(16)
        .fillColor(this.readableAccent())
        .draggable(false)
      Text(label)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.normal_text'))
        .maxLines(1)
    }
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .height(40)
    .layoutWeight(1)
    .borderRadius(12)
    .backgroundColor(BackgroundImage.subtleBgColor)
    .onClick(() => onTap())
  }

  @Builder
  ManualAddSheetBuilder() {
    Column({ space: 12 }) {
      Text('支持直接粘贴 _canvas_middle_session 值、Cookie 请求头，或 handsome.eu.org 分享链接。')
        .fontSize(13)
        .fontColor($r('app.color.transparent_text'))
        .width('100%')

      TextInput({ text: this.manualNameInput, placeholder: '备注名称（留空则验证后自动获取 姓名(学号)）' })
        .onChange((val: string) => {
          this.manualNameInput = val;
        })

      TextArea({ text: this.manualCookieInput, placeholder: '粘贴 _canvas_middle_session=... 或分享链接' })
        .height(110)
        .onChange((val: string) => {
          this.manualCookieInput = val;
        })

      if (this.manualHint !== '') {
        Text(this.manualHint)
          .fontSize(13)
          .fontColor($r('app.color.red'))
          .width('100%')
      }

      Row({ space: 10 }) {
        Button('离线保存')
          .buttonStyle(ButtonStyleMode.NORMAL)
          .layoutWeight(1)
          .enabled(!this.manualVerifying)
          .onClick(() => this.handleManualAddForceSave())

        Button(this.manualVerifying ? '验证中...' : '验证并添加')
          .fontColor(Color.White)
          .backgroundColor(this.primaryButtonBg())
          .layoutWeight(2)
          .enabled(!this.manualVerifying)
          .onClick(() => {
            this.handleManualAddSave();
          })
      }
      .width('100%')
    }
    .padding(16)
    .width('100%')
  }

  @Builder
  ManualUrlSheetBuilder() {
    Column({ space: 12 }) {
      Text('粘贴同济 Canvas 课堂签到链接（https://canvas.tongji.edu.cn/lms/mobile/forscan?courseCode=...&rollCallToken=...）')
        .fontSize(13)
        .fontColor($r('app.color.transparent_text'))
        .width('100%')

      TextArea({ text: this.manualUrlInput, placeholder: 'https://canvas.tongji.edu.cn/lms/mobile/forscan?...' })
        .height(96)
        .onChange((val: string) => {
          this.manualUrlInput = val;
        })

      Row({ space: 10 }) {
        PasteButton({
          icon: PasteIconStyle.LINES,
          text: PasteDescription.PASTE,
          buttonType: ButtonType.Capsule
        })
          .height(38)
          .fontSize(14)
          .iconSize(16)
          .fontColor(Color.White)
          .iconColor(Color.White)
          .backgroundColor(this.primaryButtonBg())
          .padding({ left: 16, right: 16 })
          .onClick(async (_event: ClickEvent, result: PasteButtonOnClickResult) => {
            if (result === PasteButtonOnClickResult.SUCCESS) {
              try {
                const data = await pasteboard.getSystemPasteboard().getData();
                this.manualUrlInput = data.getPrimaryText() ?? '';
              } catch (_e) {
                this.toast('读取剪贴板失败');
              }
            }
          })

        Button(`开始签到 (${this.selectedIds.length})`)
          .height(38)
          .fontColor(Color.White)
          .backgroundColor(this.primaryButtonBg())
          .layoutWeight(1)
          .onClick(() => {
            const url = this.manualUrlInput;
            this.showManualUrlSheet = false;
            this.launchBatchSignWithUrl(url);
          })
      }
      .width('100%')
    }
    .padding(16)
    .width('100%')
  }

  @Builder
  CourseEditorSheetBuilder() {
    Column({ space: 12 }) {
      TextInput({ text: this.courseNameInput, placeholder: '输入课程分组名称（如：高等数学）' })
        .onChange((val: string) => {
          this.courseNameInput = val;
        })

      Text(`选择组内成员（已选 ${this.courseMemberSelection.length} 人）`)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .width('100%')

      List({ space: 6 }) {
        ForEach(this.accounts, (acc: CanvasAccount) => {
          ListItem() {
            Row() {
              Checkbox()
                .select(this.courseMemberSelection.includes(acc.id))
                .selectedColor(this.primaryButtonBg())
                .onChange((checked: boolean) => {
                  if (checked) {
                    if (!this.courseMemberSelection.includes(acc.id)) {
                      this.courseMemberSelection = this.courseMemberSelection.concat([acc.id]);
                    }
                  } else {
                    this.courseMemberSelection = this.courseMemberSelection.filter((id: string): boolean => id !== acc.id);
                  }
                })
              Text(acc.displayName)
                .fontSize(15)
                .layoutWeight(1)
                .margin({ left: 8 })
            }
            .width('100%')
            .padding({ top: 6, bottom: 6 })
          }
        }, (acc: CanvasAccount) => acc.id)
      }
      .layoutWeight(1)
      .width('100%')

      Row({ space: 10 }) {
        if (this.editingCourseId !== '') {
          Button('删除分组')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .fontColor($r('app.color.red'))
            .layoutWeight(1)
            .onClick(() => {
              canvasAccountStore.deleteCourse(this.editingCourseId);
              this.showCourseSheet = false;
              this.refreshData();
              this.toast('已删除课程分组');
            })
        }
        Button('保存分组')
          .fontColor(Color.White)
          .backgroundColor(this.primaryButtonBg())
          .layoutWeight(2)
          .onClick(() => {
            canvasAccountStore.createOrUpdateCourse(this.courseNameInput, this.courseMemberSelection, this.editingCourseId);
            this.showCourseSheet = false;
            this.refreshData();
            this.toast('课程分组已保存');
          })
      }
      .width('100%')
    }
    .padding(16)
    .height('100%')
    .width('100%')
  }

  @Builder
  AccountDetailSheetBuilder() {
    Column({ space: 12 }) {
      if (this.editingAccount !== null) {
        Text('显示名称')
          .fontSize(13)
          .fontColor($r('app.color.transparent_text'))
          .width('100%')
        TextInput({ text: this.editingAccountName, placeholder: '账号显示名' })
          .onChange((val: string) => {
            this.editingAccountName = val;
          })

        Row() {
          Text('Canvas Cookie (_canvas_middle_session)')
            .fontSize(13)
            .fontColor($r('app.color.transparent_text'))
            .layoutWeight(1)
          Button(this.revealCookie ? '隐藏' : '明文查看')
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .fontSize(13)
            .fontColor(this.readableAccent())
            .onClick(() => {
              this.revealCookie = !this.revealCookie;
            })
        }
        .width('100%')

        if (this.revealCookie) {
          TextArea({ text: this.editingAccountCookie })
            .height(90)
            .onChange((val: string) => {
              this.editingAccountCookie = val;
            })
        } else {
          Text(this.editingAccountCookie === '' ? '未配置 Cookie' : maskCookieValue(this.editingAccountCookie))
            .fontSize(14)
            .padding(12)
            .width('100%')
            .borderRadius(10)
            .backgroundColor(BackgroundImage.cardBgColor)
        }

        Row({ space: 8 }) {
          Button('复制分享链接')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .layoutWeight(1)
            .onClick(() => {
              const norm = normalizeCanvasCookie(this.editingAccountCookie);
              if (norm === '') {
                this.toast('无有效 Cookie 可分享');
                return;
              }
              this.copyText(buildWebShareUrl(norm), '已复制网页签到分享链接');
            })
          Button(this.verifyingAccount ? '检测中...' : '在线校验')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .layoutWeight(1)
            .enabled(!this.verifyingAccount)
            .onClick(async () => {
              this.verifyingAccount = true;
              const res = await verifyCanvasCookie(this.editingAccountCookie);
              this.verifyingAccount = false;
              this.toast(res.message);
              if (res.valid && this.editingAccount !== null) {
                this.editingAccountName = res.displayName;
                canvasAccountStore.renameAccount(this.editingAccount.id, res.displayName);
                this.refreshData();
              }
            })
        }
        .width('100%')

        Row({ space: 10 }) {
          Button(this.editingAccount.pinned ? '取消置顶' : '置顶账号')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .layoutWeight(1)
            .onClick(() => {
              if (this.editingAccount !== null) {
                canvasAccountStore.togglePinAccount(this.editingAccount.id);
                this.showAccountSheet = false;
                this.refreshData();
              }
            })
          Button('删除账号')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .fontColor($r('app.color.red'))
            .layoutWeight(1)
            .onClick(() => {
              if (this.editingAccount !== null) {
                canvasAccountStore.deleteAccount(this.editingAccount.id);
                this.showAccountSheet = false;
                this.refreshData();
                this.toast('已删除该账号');
              }
            })
          Button('保存修改')
            .fontColor(Color.White)
            .backgroundColor(this.primaryButtonBg())
            .layoutWeight(1)
            .onClick(() => {
              if (this.editingAccount !== null) {
                canvasAccountStore.renameAccount(this.editingAccount.id, this.editingAccountName);
                if (this.revealCookie && this.editingAccountCookie.trim() !== '') {
                  canvasAccountStore.updateAccountCookie(this.editingAccount.id, this.editingAccountCookie, false);
                }
                this.showAccountSheet = false;
                this.refreshData();
                this.toast('账号信息已更新');
              }
            })
        }
        .width('100%')
      }
    }
    .padding(16)
    .width('100%')
  }

  aboutToAppear(): void {
    this.refreshData();
    this.storeListener = (): void => {
      this.refreshData();
    };
    try {
      hostContext().eventHub.on(CANVAS_STORE_UPDATED_EVENT, this.storeListener);
    } catch (_e) {
      // ignore
    }
  }

  aboutToDisappear(): void {
    if (this.storeListener !== null) {
      try {
        hostContext().eventHub.off(CANVAS_STORE_UPDATED_EVENT, this.storeListener);
      } catch (_e) {
        // ignore
      }
      this.storeListener = null;
    }
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Column({ space: 14 }) {
            // 顶部主卡片：概览 + 剪贴板一键导入 + 2x2 清晰快捷工具
            Column({ space: 12 }) {
              Row() {
                Column({ space: 2 }) {
                  Text('同济 Canvas 批量签到')
                    .fontSize(18)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.normal_text'))
                  Text('独立无状态并发直连，多账号互不干扰')
                    .fontSize(12)
                    .fontColor($r('app.color.transparent_text'))
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text(`已选 ${this.selectedIds.length} / ${this.accounts.length}`)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.readableAccent())
                  .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                  .borderRadius(12)
                  .backgroundColor('#1F1C6CE0')
              }
              .width('100%')

              // 剪贴板一级直达导入行（无二级菜单）
              Row({ space: 12 }) {
                Column({ space: 3 }) {
                  Text('剪贴板导入')
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.normal_text'))
                  Text('复制导出的 JSON 后，点击右侧直接导入')
                    .fontSize(12)
                    .fontColor($r('app.color.transparent_text'))
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                PasteButton({
                  icon: PasteIconStyle.LINES,
                  text: PasteDescription.PASTE,
                  buttonType: ButtonType.Capsule
                })
                  .height(36)
                  .fontSize(14)
                  .iconSize(16)
                  .fontColor(Color.White)
                  .iconColor(Color.White)
                  .backgroundColor(this.primaryButtonBg())
                  .padding({ left: 16, right: 16 })
                  .onClick((_event: ClickEvent, result: PasteButtonOnClickResult) => {
                    this.handleDirectClipboardImport(result);
                  })
              }
              .width('100%')
              .padding({ left: 14, right: 12, top: 12, bottom: 12 })
              .borderRadius(14)
              .backgroundColor(BackgroundImage.subtleBgColor)

              // 2×2 快捷操作格：文字完整展示，绝不截断
              Column({ space: 8 }) {
                Row({ space: 8 }) {
                  this.QuickToolButton('剪贴板导出', $r('app.media.share'), () => this.exportToClipboard())
                  this.QuickToolButton('新建课程分组', $r('app.media.sort'), () => this.openCreateCourseSheet())
                }
                .width('100%')

                Row({ space: 8 }) {
                  this.QuickToolButton('手动填 Cookie', $r('app.media.doc_plaintext_and_pencil'), () => {
                    this.manualHint = '';
                    this.showManualAddSheet = true;
                  })
                  this.QuickToolButton('输入签到链接', $r('app.media.browser'), () => {
                    this.manualUrlInput = '';
                    this.showManualUrlSheet = true;
                  })
                }
                .width('100%')
              }
              .width('100%')
            }
            .padding(16)
            .width('100%')
            .borderRadius(18)
            .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
            .backgroundColor(BackgroundImage.cardBgColor)
            .border({
              width: BackgroundImage.cardBorderWidth,
              color: BackgroundImage.cardBorderColor
            })

            // 课程分组卡片
            if (this.courses.length > 0) {
              Column({ space: 4 }) {
                Row() {
                  Text(`课程分组 (${this.courses.length})`)
                    .fontSize(14)
                    .fontColor($r('app.color.transparent_text'))
                    .fontWeight(FontWeight.Medium)
                    .layoutWeight(1)
                  Text('新建')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.readableAccent())
                    .padding({ left: 8, right: 4, top: 4, bottom: 4 })
                    .onClick(() => this.openCreateCourseSheet())
                }
                .width('100%')
                .padding({ bottom: 6 })

                ForEach(this.courses, (course: CanvasCourseGroup, idx: number) => {
                  Column() {
                    if (idx > 0) {
                      Divider()
                        .color($r('app.color.grid_border'))
                        .opacity(0.6)
                    }
                    Row({ space: 10 }) {
                      Checkbox()
                        .select(canvasAccountStore.isCourseFullySelected(course))
                        .selectedColor(this.primaryButtonBg())
                        .onClick(() => {
                          canvasAccountStore.toggleSelectCourse(course.id);
                          this.refreshData();
                        })
                      Column({ space: 2 }) {
                        Row({ space: 6 }) {
                          if (course.pinned) {
                            Text('置顶')
                              .fontSize(10)
                              .fontColor(Color.White)
                              .backgroundColor(this.primaryButtonBg())
                              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                              .borderRadius(6)
                          }
                          Text(course.name)
                            .fontSize(15)
                            .fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.normal_text'))
                        }
                        Text(`${course.memberIds.length} 名成员`)
                          .fontSize(12)
                          .fontColor($r('app.color.transparent_text'))
                      }
                      .alignItems(HorizontalAlign.Start)
                      .layoutWeight(1)
                      .onClick(() => this.openEditCourseSheet(course))

                      Text('编辑')
                        .fontSize(13)
                        .fontColor(this.readableAccent())
                        .padding({ left: 8, right: 4, top: 6, bottom: 6 })
                        .onClick(() => this.openEditCourseSheet(course))
                    }
                    .width('100%')
                    .padding({ top: 10, bottom: 10 })
                  }
                }, (course: CanvasCourseGroup) => `${course.id}_${course.memberIds.length}_${this.selectedIds.length}`)
              }
              .padding({ left: 16, right: 16, top: 14, bottom: 8 })
              .width('100%')
              .borderRadius(18)
              .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
              .backgroundColor(BackgroundImage.cardBgColor)
              .border({
                width: BackgroundImage.cardBorderWidth,
                color: BackgroundImage.cardBorderColor
              })
            }

            // 全部账号卡片（现代化分组列表 + 首字头像 + 状态点）
            Column({ space: 4 }) {
              Row() {
                Text(`全部人员 (${this.accounts.length})`)
                  .fontSize(14)
                  .fontColor($r('app.color.transparent_text'))
                  .fontWeight(FontWeight.Medium)
                  .layoutWeight(1)
                  .onClick(() => {
                    this.allExpanded = !this.allExpanded;
                  })

                if (this.accounts.length > 0) {
                  Text(this.selectedIds.length === this.accounts.length ? '全不选' : '全选')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.readableAccent())
                    .padding({ left: 8, right: 4, top: 4, bottom: 4 })
                    .onClick(() => {
                      if (this.selectedIds.length === this.accounts.length) {
                        canvasAccountStore.deselectAll();
                      } else {
                        canvasAccountStore.selectAll();
                      }
                      this.refreshData();
                    })
                }
              }
              .width('100%')
              .padding({ bottom: 6 })

              if (this.accounts.length === 0) {
                Column({ space: 8 }) {
                  Text('尚未添加 Canvas 账号')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.normal_text'))
                  Text('复制导出的账号 JSON 后直接点击上方「粘贴」按钮，或点击左下角「登录添加」。')
                    .fontSize(13)
                    .fontColor($r('app.color.transparent_text'))
                    .textAlign(TextAlign.Center)
                }
                .padding({ top: 20, bottom: 20, left: 10, right: 10 })
                .width('100%')
              } else if (this.allExpanded) {
                ForEach(this.accounts, (acc: CanvasAccount, idx: number) => {
                  Column() {
                    if (idx > 0) {
                      Divider()
                        .color($r('app.color.grid_border'))
                        .opacity(0.6)
                    }
                    Row({ space: 10 }) {
                      Checkbox()
                        .select(this.selectedIds.includes(acc.id))
                        .selectedColor(this.primaryButtonBg())
                        .onClick(() => {
                          canvasAccountStore.toggleSelectAccount(acc.id);
                          this.refreshData();
                        })

                      // 首字头像徽章
                      Stack() {
                        Text(this.avatarInitial(acc.displayName))
                          .fontSize(15)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(this.readableAccent())
                      }
                      .width(36)
                      .height(36)
                      .borderRadius(18)
                      .backgroundColor('#1F1C6CE0')

                      Column({ space: 3 }) {
                        Row({ space: 6 }) {
                          if (acc.pinned) {
                            Text('置顶')
                              .fontSize(10)
                              .fontColor(Color.White)
                              .backgroundColor(this.primaryButtonBg())
                              .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                              .borderRadius(6)
                          }
                          Text(acc.displayName)
                            .fontSize(16)
                            .fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.normal_text'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }

                        Row({ space: 5 }) {
                          Circle({ width: 6, height: 6 })
                            .fill(canvasAccountStore.getCookie(acc.id) !== '' ? $r('app.color.green') : $r('app.color.red'))
                          Text(canvasAccountStore.getCookie(acc.id) !== '' ? '凭证已安全存储' : '缺少 Cookie')
                            .fontSize(12)
                            .fontColor(canvasAccountStore.getCookie(acc.id) !== '' ? $r('app.color.green') : $r('app.color.red'))
                        }
                        .alignItems(VerticalAlign.Center)
                      }
                      .alignItems(HorizontalAlign.Start)
                      .layoutWeight(1)
                      .onClick(() => this.openAccountDetail(acc))

                      Text('管理')
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.readableAccent())
                        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                        .borderRadius(10)
                        .backgroundColor('#141C6CE0')
                        .onClick(() => this.openAccountDetail(acc))
                    }
                    .width('100%')
                    .padding({ top: 11, bottom: 11 })
                  }
                }, (acc: CanvasAccount) => `${acc.id}_${acc.displayName}_${acc.pinned}_${this.selectedIds.includes(acc.id)}`)
              }
            }
            .padding({ left: 16, right: 16, top: 14, bottom: 8 })
            .width('100%')
            .borderRadius(18)
            .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
            .backgroundColor(BackgroundImage.cardBgColor)
            .border({
              width: BackgroundImage.cardBorderWidth,
              color: BackgroundImage.cardBorderColor
            })
          }
          .padding({ left: 14, right: 14, top: 12, bottom: 20 })
          .width('100%')
        }
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .layoutWeight(1)
        .width('100%')

        // 底部悬浮操作栏
        Row({ space: 12 }) {
          Button('登录添加')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .fontColor(this.readableAccent())
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .height(46)
            .layoutWeight(1)
            .onClick(() => {
              this.pathStack.pushPath({ name: 'CanvasLogin' });
            })

          Button(`一键扫码签到 (${this.selectedIds.length})`)
            .height(46)
            .layoutWeight(1.8)
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .backgroundColor(Color.Transparent)
            .linearGradient({
              angle: 90,
              colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
            })
            .borderRadius(23)
            .onClick(() => {
              this.startQrScanAndSign();
            })
        }
        .padding({ left: 14, right: 14, top: 10, bottom: 16 })
        .width('100%')
        .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
        .backgroundColor(BackgroundImage.cardBgColor)
      }
      .width('100%')
      .height('100%')
      .bindSheet($$this.showManualAddSheet, this.ManualAddSheetBuilder(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.CENTER,
        title: { title: '手动添加 Canvas 账号', subtitle: '支持 Cookie 或分享链接' }
      })
      .bindSheet($$this.showManualUrlSheet, this.ManualUrlSheetBuilder(), {
        detents: [SheetSize.MEDIUM],
        preferType: SheetType.CENTER,
        title: { title: '手动输入签到链接', subtitle: '直接触发批量签到' }
      })
      .bindSheet($$this.showCourseSheet, this.CourseEditorSheetBuilder(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.CENTER,
        title: { title: this.editingCourseId === '' ? '新建课程分组' : '编辑课程分组' }
      })
      .bindSheet($$this.showAccountSheet, this.AccountDetailSheetBuilder(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.CENTER,
        title: { title: '账号详情与管理' }
      })
    }
    .title('Canvas 课堂签到', {
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .menus([
      {
        value: '签到历史',
        icon: $r('app.media.list_square_bill'),
        action: (): void => {
          this.pathStack.pushPath({ name: 'CanvasHistory' });
        }
      },
      {
        value: '导出到剪贴板',
        icon: $r('app.media.share'),
        action: (): void => this.exportToClipboard()
      }
    ])
    .backButtonIcon($r('app.media.close'))
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.refreshData();
    })
    .onShown(() => {
      this.refreshData();
    })
  }
}
