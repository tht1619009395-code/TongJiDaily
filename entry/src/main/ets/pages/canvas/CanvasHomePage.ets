import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { hostContext } from '../../constants/BasicConstants';
import BackgroundImage, { presetColor } from '../../utils/BgImageManager';
import * as tools from '../../utils/tools';
import canvasAccountStore, { CANVAS_STORE_UPDATED_EVENT } from '../../utils/canvas/CanvasAccountStore';
import {
  exportCurrentStoreToJson,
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

  private refreshData(): void {
    this.accounts = canvasAccountStore.listAccounts();
    this.courses = canvasAccountStore.listCourses();
    this.selectedIds = canvasAccountStore.getSelectedIds();
  }

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2200 });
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

  private async startQrScanAndSign(): Promise<void> {
    if (this.selectedIds.length === 0) {
      this.toast('请先勾选至少一个要签到的 Canvas 账号');
      return;
    }
    const options: scanBarcode.ScanOptions = {
      scanTypes: [
        scanCore.ScanType.QR_CODE,
        scanCore.ScanType.AZTEC_CODE,
        scanCore.ScanType.DATA_MATRIX_CODE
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
      // 用户主动取消扫码不弹错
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

  private async importFromClipboard(): Promise<void> {
    try {
      const data = await pasteboard.getSystemPasteboard().getData();
      const text = data.getPrimaryText();
      if (!text || text.trim() === '') {
        this.toast('剪贴板为空');
        return;
      }
      const summary = importJsonIntoStore(text);
      if (summary.errorMessage !== '') {
        this.toast(summary.errorMessage);
        return;
      }
      this.refreshData();
      this.toast(`导入成功：${summary.importedUsers} 个账号，${summary.importedCourses} 个课程组`);
    } catch (error) {
      const err = error as BusinessError;
      this.toast(`读取剪贴板失败：${err.message ?? err.code}`);
    }
  }

  private async importFromJsonFile(): Promise<void> {
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['JSON 备份|.json'];
      const viewPicker = new picker.DocumentViewPicker(hostContext() as common.UIAbilityContext);
      const uris: string[] = await viewPicker.select(options);
      if (uris.length === 0) {
        return;
      }
      const file = fileIo.openSync(uris[0], fileIo.OpenMode.READ_ONLY);
      let content = '';
      try {
        const stat = fileIo.statSync(file.fd);
        const buf = new ArrayBuffer(stat.size);
        fileIo.readSync(file.fd, buf);
        const decoder = util.TextDecoder.create('utf-8');
        content = decoder.decodeToString(new Uint8Array(buf));
      } finally {
        fileIo.closeSync(file);
      }
      const summary = importJsonIntoStore(content);
      if (summary.errorMessage !== '') {
        this.toast(summary.errorMessage);
        return;
      }
      this.refreshData();
      this.toast(`文件导入成功：${summary.importedUsers} 个账号，${summary.importedCourses} 个课程组`);
    } catch (error) {
      const err = error as BusinessError;
      this.toast(`文件导入失败：${err.message ?? err.code}`);
    }
  }

  private exportToJsonFile(): void {
    const json = exportCurrentStoreToJson();
    tools.saveStringToFile(
      this.getUIContext(),
      `TongJi_Canvas_Backup_${Date.now()}.json`,
      'JSON 备份|.json',
      json
    );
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
          .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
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
        Button('粘贴剪贴板')
          .buttonStyle(ButtonStyleMode.NORMAL)
          .layoutWeight(1)
          .onClick(async () => {
            try {
              const data = await pasteboard.getSystemPasteboard().getData();
              this.manualUrlInput = data.getPrimaryText() ?? '';
            } catch (_e) {
              this.toast('读取剪贴板失败');
            }
          })
        Button(`开始签到 (${this.selectedIds.length})`)
          .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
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
                .selectedColor(presetColor[BackgroundImage.themeColor].accentColor)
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
          .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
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
            .backgroundColor($r('app.color.grid_background'))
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
            .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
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
          Column({ space: 12 }) {
            // 顶部状态概览卡片
            Column({ space: 6 }) {
              Row() {
                Text('同济 Canvas 课堂批量签到')
                  .fontSize(17)
                  .fontWeight(FontWeight.Bold)
                  .layoutWeight(1)
                Text(`${this.selectedIds.length} / ${this.accounts.length} 已选`)
                  .fontSize(13)
                  .fontColor(presetColor[BackgroundImage.themeColor].accentColor)
                  .fontWeight(FontWeight.Medium)
              }
              .width('100%')

              Text('所有 _canvas_middle_session 均加密保存在本机，批量签到采用独立无状态并发请求，杜绝跨账号串 Cookie。')
                .fontSize(12)
                .fontColor($r('app.color.transparent_text'))
                .width('100%')
            }
            .padding(14)
            .width('100%')
            .borderRadius(18)
            .backgroundColor($r('app.color.grid_background'))

            // 课程分组区
            if (this.courses.length > 0) {
              Column({ space: 8 }) {
                Row() {
                  Text('课程分组')
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .layoutWeight(1)
                  Button('新建分组')
                    .buttonStyle(ButtonStyleMode.TEXTUAL)
                    .fontSize(13)
                    .fontColor(presetColor[BackgroundImage.themeColor].accentColor)
                    .onClick(() => this.openCreateCourseSheet())
                }
                .width('100%')

                ForEach(this.courses, (course: CanvasCourseGroup) => {
                  Row() {
                    Checkbox()
                      .select(canvasAccountStore.isCourseFullySelected(course))
                      .selectedColor(presetColor[BackgroundImage.themeColor].accentColor)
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
                            .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
                            .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                            .borderRadius(6)
                        }
                        Text(course.name)
                          .fontSize(15)
                          .fontWeight(FontWeight.Medium)
                      }
                      Text(`${course.memberIds.length} 名成员`)
                        .fontSize(12)
                        .fontColor($r('app.color.transparent_text'))
                    }
                    .alignItems(HorizontalAlign.Start)
                    .layoutWeight(1)
                    .margin({ left: 8 })
                    .onClick(() => this.openEditCourseSheet(course))

                    Button('编辑')
                      .buttonStyle(ButtonStyleMode.TEXTUAL)
                      .fontSize(13)
                      .onClick(() => this.openEditCourseSheet(course))
                  }
                  .width('100%')
                  .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                  .borderRadius(14)
                  .backgroundColor($r('app.color.normal_background'))
                }, (course: CanvasCourseGroup) => `${course.id}_${course.memberIds.length}_${this.selectedIds.length}`)
              }
              .padding(14)
              .width('100%')
              .borderRadius(18)
              .backgroundColor($r('app.color.grid_background'))
            }

            // 全部账号区
            Column({ space: 8 }) {
              Row() {
                Text(`全部人员 (${this.accounts.length})`)
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .layoutWeight(1)
                  .onClick(() => {
                    this.allExpanded = !this.allExpanded;
                  })

                if (this.accounts.length > 0) {
                  Button(this.selectedIds.length === this.accounts.length ? '全不选' : '全选')
                    .buttonStyle(ButtonStyleMode.TEXTUAL)
                    .fontSize(13)
                    .fontColor(presetColor[BackgroundImage.themeColor].accentColor)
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

              if (this.accounts.length === 0) {
                Column({ space: 8 }) {
                  Text('尚未添加 Canvas 账号')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                  Text('点击下方「登录添加」通过同济统一身份认证（支持微信扫码）自动抓取登录态，或通过右上角菜单导入 Android/iOS 备份。')
                    .fontSize(13)
                    .fontColor($r('app.color.transparent_text'))
                    .textAlign(TextAlign.Center)
                }
                .padding({ top: 20, bottom: 20, left: 12, right: 12 })
                .width('100%')
              } else if (this.allExpanded) {
                ForEach(this.accounts, (acc: CanvasAccount) => {
                  Row() {
                    Checkbox()
                      .select(this.selectedIds.includes(acc.id))
                      .selectedColor(presetColor[BackgroundImage.themeColor].accentColor)
                      .onClick(() => {
                        canvasAccountStore.toggleSelectAccount(acc.id);
                        this.refreshData();
                      })

                    Column({ space: 2 }) {
                      Row({ space: 6 }) {
                        if (acc.pinned) {
                          Text('置顶')
                            .fontSize(10)
                            .fontColor(Color.White)
                            .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
                            .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                            .borderRadius(6)
                        }
                        Text(acc.displayName)
                          .fontSize(15)
                          .fontWeight(FontWeight.Medium)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }

                      Text(canvasAccountStore.getCookie(acc.id) !== '' ? '凭证已安全存储' : '缺少 Cookie')
                        .fontSize(12)
                        .fontColor(canvasAccountStore.getCookie(acc.id) !== '' ? $r('app.color.green') : $r('app.color.red'))
                    }
                    .alignItems(HorizontalAlign.Start)
                    .layoutWeight(1)
                    .margin({ left: 8 })
                    .onClick(() => this.openAccountDetail(acc))

                    Button('详情')
                      .buttonStyle(ButtonStyleMode.TEXTUAL)
                      .fontSize(13)
                      .onClick(() => this.openAccountDetail(acc))
                  }
                  .width('100%')
                  .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                  .borderRadius(14)
                  .backgroundColor($r('app.color.normal_background'))
                }, (acc: CanvasAccount) => `${acc.id}_${acc.displayName}_${acc.pinned}_${this.selectedIds.includes(acc.id)}`)
              }
            }
            .padding(14)
            .width('100%')
            .borderRadius(18)
            .backgroundColor($r('app.color.grid_background'))
          }
          .padding({ left: 12, right: 12, top: 8, bottom: 16 })
          .width('100%')
        }
        .layoutWeight(1)
        .width('100%')

        // 底部悬浮操作栏（Floating Dock）
        Row({ space: 10 }) {
          Button('登录添加')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .height(44)
            .layoutWeight(1)
            .onClick(() => {
              this.pathStack.pushPath({ name: 'CanvasLogin' });
            })

          Button(`一键扫码签到 (${this.selectedIds.length})`)
            .height(44)
            .layoutWeight(2)
            .fontColor(Color.White)
            .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
            .onClick(() => {
              this.startQrScanAndSign();
            })
        }
        .padding({ left: 14, right: 14, top: 10, bottom: 14 })
        .width('100%')
        .backgroundBlurStyle(BackgroundImage.blurLevel)
        .backgroundColor(BackgroundImage.blurLevel === undefined ? $r('app.color.normal_background') : undefined)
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
      backgroundBlurStyle: BackgroundImage.blurLevel,
      backgroundColor: BackgroundImage.blurLevel === undefined ? BackgroundImage.titleBackgroundColor : Color.Transparent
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
        value: '更多操作',
        icon: $r('app.media.more'),
        action: (): void => {
          this.showManualAddSheet = true;
        }
      }
    ])
    .toolbarConfiguration([
      {
        value: '签到历史',
        icon: $r('app.media.list_square_bill'),
        action: (): void => {
          this.pathStack.pushPath({ name: 'CanvasHistory' });
        }
      },
      {
        value: '粘贴Cookie',
        icon: $r('app.media.doc_plaintext_and_pencil'),
        action: (): void => {
          this.manualHint = '';
          this.showManualAddSheet = true;
        }
      },
      {
        value: '课程分组',
        icon: $r('app.media.sort'),
        action: (): void => this.openCreateCourseSheet()
      },
      {
        value: '输入链接',
        icon: $r('app.media.browser'),
        action: (): void => {
          this.manualUrlInput = '';
          this.showManualUrlSheet = true;
        }
      },
      {
        value: '导入/导出',
        icon: $r('app.media.share'),
        action: (): void => {
          this.getUIContext().showActionSheet({
            title: '跨平台备份（兼容 Android/iOS TongJi_Canvas）',
            message: '可与 Android/iOS 客户端无缝互通账号与课程分组',
            autoCancel: true,
            sheets: [
              { title: '导出 JSON 到剪贴板', action: () => { this.copyText(exportCurrentStoreToJson(), '已复制备份 JSON 到剪贴板'); } },
              { title: '从剪贴板导入 JSON', action: () => { this.importFromClipboard(); } },
              { title: '导出为 .json 文件', action: () => { this.exportToJsonFile(); } },
              { title: '从 .json 文件导入', action: () => { this.importFromJsonFile(); } }
            ]
          });
        }
      }
    ])
    .backButtonIcon($r('app.media.close'))
    .backgroundColor(BackgroundImage.showImage ? Color.Transparent : $r('app.color.normal_background'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.refreshData();
    })
    .onShown(() => {
      this.refreshData();
    })
  }
}
