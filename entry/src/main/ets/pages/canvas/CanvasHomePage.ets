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
  BatchTjPreview,
  DecodedBatchCourse,
  DecodedBatchUser,
  exportCurrentStoreWithStats,
  formatImportSummaryText,
  importBatchTjWithOptions,
  parseBatchTjBackup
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

  // 从 BatchTJ 导入弹窗状态
  @State showBatchTjSheet: boolean = false;
  @State batchTjInput: string = '';
  @State batchTjVerifyOnline: boolean = false;
  @State batchTjImporting: boolean = false;
  @State batchTjPreview: BatchTjPreview = {
    valid: false,
    users: [],
    courses: [],
    skippedUsers: 0,
    errorMessage: ''
  };
  @State batchTjStatusHint: string = '';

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

  private updateBatchTjInput(raw: string): void {
    this.batchTjInput = raw;
    this.batchTjStatusHint = '';
    if (raw.trim() === '') {
      this.batchTjPreview = { valid: false, users: [], courses: [], skippedUsers: 0, errorMessage: '' };
      return;
    }
    this.batchTjPreview = parseBatchTjBackup(raw);
  }

  private openBatchTjImportSheet(): void {
    this.batchTjInput = '';
    this.batchTjStatusHint = '';
    this.batchTjImporting = false;
    this.batchTjPreview = { valid: false, users: [], courses: [], skippedUsers: 0, errorMessage: '' };
    this.showBatchTjSheet = true;
  }

  private async readBatchTjFromClipboard(): Promise<void> {
    try {
      const data = await pasteboard.getSystemPasteboard().getData();
      const text = data.getPrimaryText() ?? '';
      if (text.trim() === '') {
        this.batchTjStatusHint = '剪贴板为空，请先在 BatchTJ 中点击「导出」';
        return;
      }
      this.updateBatchTjInput(text);
      if (!this.batchTjPreview.valid) {
        this.batchTjStatusHint = this.batchTjPreview.errorMessage;
      }
    } catch (error) {
      const err = error as BusinessError;
      this.batchTjStatusHint = `读取剪贴板失败（${err.message ?? err.code}），可直接长按粘贴到下方输入框`;
    }
  }

  private async readBatchTjFromJsonFile(): Promise<void> {
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['JSON 备份|.json', '文本文件|.txt'];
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
      this.updateBatchTjInput(content);
      if (!this.batchTjPreview.valid) {
        this.batchTjStatusHint = this.batchTjPreview.errorMessage;
      }
    } catch (error) {
      const err = error as BusinessError;
      this.batchTjStatusHint = `读取文件失败：${err.message ?? err.code}`;
    }
  }

  private async confirmBatchTjImport(): Promise<void> {
    if (!this.batchTjPreview.valid || this.batchTjImporting) {
      return;
    }
    this.batchTjImporting = true;
    this.batchTjStatusHint = this.batchTjVerifyOnline ? '正在并发校验 Cookie 并导入...' : '正在导入账号与课程分组...';
    const summary = await importBatchTjWithOptions(this.batchTjInput, this.batchTjVerifyOnline);
    this.batchTjImporting = false;
    if (summary.errorMessage !== '') {
      this.batchTjStatusHint = summary.errorMessage;
      return;
    }
    this.refreshData();
    this.showBatchTjSheet = false;
    this.toast(formatImportSummaryText(summary));
  }

  private showExportOptions(): void {
    const stats = exportCurrentStoreWithStats();
    if (stats.accountCount === 0) {
      this.toast('暂无包含有效 Cookie 的账号可导出');
      return;
    }
    this.getUIContext().showActionSheet({
      title: '导出为 BatchTJ 兼容格式',
      message: `将导出 ${stats.accountCount} 个账号与 ${stats.courseCount} 个课程分组（与 Android/iOS 版 BatchTJ 完全互通）`,
      autoCancel: true,
      sheets: [
        {
          title: '复制到剪贴板（推荐）',
          action: () => {
            this.copyText(
              stats.json,
              `已复制 ${stats.accountCount} 个账号${stats.courseCount > 0 ? `、${stats.courseCount} 个课程分组` : ''}到剪贴板`
            );
          }
        },
        {
          title: '保存为 .json 备份文件',
          action: () => {
            tools.saveStringToFile(
              this.getUIContext(),
              `BatchTJ_Backup_${Date.now()}.json`,
              'JSON 备份|.json',
              stats.json
            );
          }
        }
      ]
    });
  }

  private showAddAccountMenu(): void {
    this.getUIContext().showActionSheet({
      title: '添加 Canvas 账号',
      message: '选择添加或迁移方式',
      autoCancel: true,
      sheets: [
        {
          title: '从 BatchTJ 导出内容导入（支持剪贴板 / JSON 文件）',
          action: () => this.openBatchTjImportSheet()
        },
        {
          title: '同济统一身份认证登录（支持微信扫码）',
          action: () => {
            this.pathStack.pushPath({ name: 'CanvasLogin' });
          }
        },
        {
          title: '手动粘贴单个 Cookie 或分享链接',
          action: () => {
            this.manualHint = '';
            this.showManualAddSheet = true;
          }
        },
        {
          title: '新建课程分组',
          action: () => this.openCreateCourseSheet()
        },
        {
          title: '手动输入课堂签到链接',
          action: () => {
            this.manualUrlInput = '';
            this.showManualUrlSheet = true;
          }
        }
      ]
    });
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
  BatchTjImportSheetBuilder() {
    Column({ space: 12 }) {
      Text('在 Android / iOS 版 BatchTJ 点击「导出」后，可一键读取剪贴板、选择 .json 文件，或直接粘贴导出文本（完整兼容 users/courses、旧版数组与分享链接）。')
        .fontSize(13)
        .fontColor($r('app.color.transparent_text'))
        .width('100%')

      Row({ space: 10 }) {
        Button('读取剪贴板')
          .height(38)
          .layoutWeight(1)
          .fontColor(Color.White)
          .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
          .onClick(() => {
            this.readBatchTjFromClipboard();
          })

        Button('选择 .json 文件')
          .buttonStyle(ButtonStyleMode.NORMAL)
          .height(38)
          .layoutWeight(1)
          .onClick(() => {
            this.readBatchTjFromJsonFile();
          })
      }
      .width('100%')

      TextArea({
        text: this.batchTjInput,
        placeholder: '在此粘贴 BatchTJ 导出的 JSON（如 {"users":[...],"courses":[...]}）'
      })
        .height(105)
        .width('100%')
        .onChange((val: string) => {
          this.updateBatchTjInput(val);
        })

      if (this.batchTjPreview.valid) {
        Column({ space: 6 }) {
          Row() {
            Text(`已识别 ${this.batchTjPreview.users.length} 个账号` +
              (this.batchTjPreview.courses.length > 0 ? `、${this.batchTjPreview.courses.length} 个课程分组` : ''))
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.green'))
              .layoutWeight(1)
            if (this.batchTjPreview.skippedUsers > 0) {
              Text(`跳过 ${this.batchTjPreview.skippedUsers} 项无效`)
                .fontSize(12)
                .fontColor($r('app.color.transparent_text'))
            }
          }
          .width('100%')

          Scroll() {
            Column({ space: 4 }) {
              ForEach(this.batchTjPreview.users, (u: DecodedBatchUser, idx: number) => {
                Row() {
                  Text(`${idx + 1}. ${u.displayName}`)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .layoutWeight(1)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(maskCookieValue(u.cookieValue))
                    .fontSize(11)
                    .fontColor($r('app.color.transparent_text'))
                }
                .width('100%')
              }, (u: DecodedBatchUser, idx: number) => `${idx}_${u.displayName}`)

              if (this.batchTjPreview.courses.length > 0) {
                Text('课程分组：' + this.batchTjPreview.courses
                  .map((c: DecodedBatchCourse): string => `${c.name}(${c.members.length}人)`)
                  .join('、'))
                  .fontSize(12)
                  .fontColor(presetColor[BackgroundImage.themeColor].accentColor)
                  .margin({ top: 4 })
                  .width('100%')
              }
            }
            .width('100%')
          }
          .constraintSize({ maxHeight: 120 })
          .width('100%')
        }
        .padding(12)
        .width('100%')
        .borderRadius(12)
        .backgroundColor($r('app.color.grid_background'))
      } else if (this.batchTjStatusHint !== '' || this.batchTjPreview.errorMessage !== '') {
        Text(this.batchTjStatusHint !== '' ? this.batchTjStatusHint : this.batchTjPreview.errorMessage)
          .fontSize(13)
          .fontColor($r('app.color.red'))
          .width('100%')
      }

      Row() {
        Column({ space: 2 }) {
          Text('导入前在线验证 Cookie 有效性')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
          Text('开启后会联网校验并自动补全 姓名(学号)，关闭则秒速离线导入')
            .fontSize(11)
            .fontColor($r('app.color.transparent_text'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Toggle({ type: ToggleType.Switch, isOn: $$this.batchTjVerifyOnline })
          .selectedColor(presetColor[BackgroundImage.themeColor].accentColor)
      }
      .width('100%')
      .padding({ top: 2, bottom: 2 })

      Button(this.batchTjImporting
        ? '正在导入...'
        : (this.batchTjPreview.valid
          ? `确认导入（${this.batchTjPreview.users.length} 个账号）`
          : '请先读取或粘贴 BatchTJ 导出内容'))
        .height(44)
        .width('100%')
        .fontColor(Color.White)
        .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
        .enabled(this.batchTjPreview.valid && !this.batchTjImporting)
        .onClick(() => {
          this.confirmBatchTjImport();
        })
    }
    .padding(16)
    .width('100%')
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
            // 顶部状态概览与 BatchTJ 快捷导入栏
            Column({ space: 10 }) {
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

              Text('支持直接导入 Android/iOS 版 BatchTJ 导出的账号与课程分组，独立并发直连签到，杜绝跨账号串 Cookie。')
                .fontSize(12)
                .fontColor($r('app.color.transparent_text'))
                .width('100%')

              Row({ space: 8 }) {
                Button('从 BatchTJ 导入')
                  .height(34)
                  .fontSize(13)
                  .layoutWeight(1.3)
                  .fontColor(Color.White)
                  .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
                  .onClick(() => this.openBatchTjImportSheet())

                Button('导出备份')
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .height(34)
                  .fontSize(13)
                  .layoutWeight(0.9)
                  .onClick(() => this.showExportOptions())

                Button('输入链接')
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .height(34)
                  .fontSize(13)
                  .layoutWeight(0.9)
                  .onClick(() => {
                    this.manualUrlInput = '';
                    this.showManualUrlSheet = true;
                  })
              }
              .width('100%')
            }
            .padding(14)
            .width('100%')
            .borderRadius(16)
            .backgroundColor($r('app.color.grid_background'))

            // 课程分组区
            if (this.courses.length > 0) {
              Column({ space: 8 }) {
                Row() {
                  Text('课程分组')
                    .fontSize(14)
                    .fontColor($r('app.color.transparent_text'))
                    .fontWeight(FontWeight.Medium)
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
                  .borderRadius(12)
                  .backgroundColor($r('app.color.normal_background'))
                }, (course: CanvasCourseGroup) => `${course.id}_${course.memberIds.length}_${this.selectedIds.length}`)
              }
              .padding(14)
              .width('100%')
              .borderRadius(16)
              .backgroundColor($r('app.color.grid_background'))
            }

            // 全部账号区
            Column({ space: 8 }) {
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
                Column({ space: 10 }) {
                  Text('尚未添加 Canvas 账号')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                  Text('你可以直接导入 BatchTJ 导出的 JSON / 剪贴板数据，或通过同济统一身份认证登录添加。')
                    .fontSize(13)
                    .fontColor($r('app.color.transparent_text'))
                    .textAlign(TextAlign.Center)

                  Row({ space: 10 }) {
                    Button('从 BatchTJ 导入')
                      .height(38)
                      .layoutWeight(1)
                      .fontColor(Color.White)
                      .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
                      .onClick(() => this.openBatchTjImportSheet())

                    Button('统一认证登录')
                      .buttonStyle(ButtonStyleMode.NORMAL)
                      .height(38)
                      .layoutWeight(1)
                      .onClick(() => {
                        this.pathStack.pushPath({ name: 'CanvasLogin' });
                      })
                  }
                  .width('100%')
                  .margin({ top: 4 })
                }
                .padding({ top: 16, bottom: 16, left: 8, right: 8 })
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
                  .borderRadius(12)
                  .backgroundColor($r('app.color.normal_background'))
                }, (acc: CanvasAccount) => `${acc.id}_${acc.displayName}_${acc.pinned}_${this.selectedIds.includes(acc.id)}`)
              }
            }
            .padding(14)
            .width('100%')
            .borderRadius(16)
            .backgroundColor($r('app.color.grid_background'))
          }
          .padding({ left: 12, right: 12, top: 8, bottom: 16 })
          .width('100%')
        }
        .layoutWeight(1)
        .width('100%')

        // 底部悬浮操作栏（Floating Dock）
        Row({ space: 10 }) {
          Button('添加 / 导入')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .height(44)
            .layoutWeight(1)
            .onClick(() => this.showAddAccountMenu())

          Button(`一键扫码签到 (${this.selectedIds.length})`)
            .height(44)
            .layoutWeight(1.8)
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
      .bindSheet($$this.showBatchTjSheet, this.BatchTjImportSheetBuilder(), {
        detents: [SheetSize.LARGE],
        preferType: SheetType.CENTER,
        title: { title: '从 BatchTJ 导入账号', subtitle: '支持剪贴板 / JSON 文件 / 分享链接' }
      })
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
        value: '从 BatchTJ 导入',
        icon: $r('app.media.checkmark_clipboard'),
        action: (): void => this.openBatchTjImportSheet()
      },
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
        action: (): void => this.showAddAccountMenu()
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
