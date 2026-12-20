import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import {
  CanvasAccountFull,
  CanvasSignItemResult,
  CanvasSignNavParam,
  generateId
} from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import { signBatchAccounts, validateCanvasQrUrl } from '../../core/canvas/CanvasClient';
import { MascotEmptyView, SectionTitleBar } from '../components/CommonWidgets';

@Builder
export function CanvasSignPageBuilder() {
  CanvasSignPage()
}

@ComponentV2
export struct CanvasSignPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local qrUrlInput: string = '';
  @Local isRunning: boolean = false;
  @Local results: CanvasSignItemResult[] = [];
  @Local lastQrUrl: string = '';

  private toast(msg: string): void {
    this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
  }

  private async startScan(): Promise<void> {
    const ctx = AppState.getHostContext();
    if (ctx === null) {
      return;
    }
    const opts: scanBarcode.ScanOptions = {
      scanTypes: [scanCore.ScanType.QR_CODE, scanCore.ScanType.AZTEC_CODE, scanCore.ScanType.DATAMATRIX_CODE],
      enableMultiMode: false,
      enableAlbum: true
    };
    try {
      const res = await scanBarcode.startScanForResult(ctx as common.UIAbilityContext, opts);
      const raw = (res.originalValue ?? '').trim();
      if (raw === '') {
        return;
      }
      this.qrUrlInput = raw;
      await this.executeBatchSign(raw, false);
    } catch (e) {
      const err = e as BusinessError;
      if (err.code !== 1000500002) {
        this.toast(`扫码未完成：${err.message || err.code}`);
      }
    }
  }

  private async executeBatchSign(rawUrl: string, retryFailedOnly: boolean): Promise<void> {
    if (this.isRunning) {
      return;
    }
    const check = validateCanvasQrUrl(rawUrl);
    if (!check.valid) {
      this.toast(check.errorMessage);
      return;
    }
    let targets: CanvasAccountFull[] = AppState.getFullCanvasAccounts(true);
    if (retryFailedOnly && this.results.length > 0) {
      const failedIds: Set<string> = new Set();
      for (let i = 0; i < this.results.length; i++) {
        if (!this.results[i].positive) {
          failedIds.add(this.results[i].accountId);
        }
      }
      targets = targets.filter((a: CanvasAccountFull) => failedIds.has(a.id));
    }
    if (targets.length === 0) {
      this.toast(retryFailedOnly ? '没有需要重试的失败账号' : '请先在账号页勾选至少一个账号');
      return;
    }

    this.isRunning = true;
    this.lastQrUrl = check.normalizedUrl;
    const batchOut = await signBatchAccounts(targets, check.normalizedUrl);

    if (retryFailedOnly && this.results.length > 0) {
      const map: Map<string, CanvasSignItemResult> = new Map();
      for (let i = 0; i < this.results.length; i++) {
        map.set(this.results[i].accountId, this.results[i]);
      }
      for (let i = 0; i < batchOut.length; i++) {
        map.set(batchOut[i].accountId, batchOut[i]);
      }
      const merged: CanvasSignItemResult[] = [];
      map.forEach((v: CanvasSignItemResult) => merged.push(v));
      this.results = merged;
    } else {
      this.results = batchOut;
    }
    this.isRunning = false;

    const okCount = this.results.filter((r: CanvasSignItemResult) => r.positive).length;
    const summaryParts: string[] = [];
    for (let i = 0; i < this.results.length; i++) {
      summaryParts.push(`${this.results[i].displayName}:${this.results[i].label}`);
    }
    AppState.addCanvasHistory({
      id: generateId('ch'),
      timestampMs: Date.now(),
      qrUrl: check.normalizedUrl,
      successCount: okCount,
      totalCount: this.results.length,
      summary: summaryParts.join('、')
    });
    this.toast(`批量签到完成：${okCount}/${this.results.length} 成功`);
  }

  private positiveCount(): number {
    return this.results.filter((r: CanvasSignItemResult) => r.positive).length;
  }

  private hasFailed(): boolean {
    return this.results.some((r: CanvasSignItemResult) => !r.positive);
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 14 }) {
          // 扫码与手动输入区
          Column({ space: 10 }) {
            SectionTitleBar({
              title: '发起并发签到',
              badge: `已选 ${AppState.canvasAccounts.filter(a => a.selected).length} 账号`
            })

            Button(this.isRunning ? '正在并发签到...' : '调用鸿蒙原生扫码')
              .width('100%')
              .height(46)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .backgroundColor($r('app.color.accent'))
              .enabled(!this.isRunning)
              .onClick(() => { this.startScan(); })

            Row({ space: 8 }) {
              TextInput({ text: this.qrUrlInput, placeholder: '或手动粘贴 Canvas 签到链接' })
                .layoutWeight(1)
                .onChange((v: string) => { this.qrUrlInput = v; })
              Button('执行')
                .height(40)
                .fontColor($r('app.color.accent'))
                .backgroundColor($r('app.color.accent_soft'))
                .enabled(!this.isRunning)
                .onClick(() => { this.executeBatchSign(this.qrUrlInput, false); })
            }
            .width('100%')

            if (this.isRunning) {
              Progress({ value: 50, total: 100, type: ProgressType.Linear })
                .width('100%')
                .color($r('app.color.accent'))
            }
          }
          .width('100%')
          .padding(16)
          .borderRadius(20)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 0.7, color: $r('app.color.card_border') })

          // 签到结果列表
          Column({ space: 8 }) {
            Row() {
              SectionTitleBar({
                title: '执行结果',
                badge: this.results.length > 0 ? `${this.positiveCount()}/${this.results.length} 成功` : ''
              })
            }
            .width('100%')

            if (this.results.length === 0) {
              MascotEmptyView({ message: '点击上方扫码按钮，即可对所有已选账号无状态并发签到~' })
            } else {
              if (this.hasFailed()) {
                Button('仅重试失败账号')
                  .width('100%')
                  .height(38)
                  .fontSize(13)
                  .fontColor($r('app.color.warning'))
                  .backgroundColor($r('app.color.warning_soft'))
                  .enabled(!this.isRunning)
                  .onClick(() => {
                    this.executeBatchSign(this.lastQrUrl || this.qrUrlInput, true);
                  })
              }

              ForEach(this.results, (item: CanvasSignItemResult) => {
                Row({ space: 10 }) {
                  Column({ space: 2 }) {
                    Text(item.displayName)
                      .fontSize(14.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    Text(item.detail)
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary'))
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)

                  Text(item.label)
                    .fontSize(11.5)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(item.positive ? $r('app.color.success') : $r('app.color.danger'))
                    .backgroundColor(item.positive ? $r('app.color.success_soft') : $r('app.color.danger_soft'))
                    .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                    .borderRadius(999)
                }
                .width('100%')
                .padding(12)
                .borderRadius(13)
                .backgroundColor($r('app.color.inner_bg'))
              }, (item: CanvasSignItemResult) => `res_${item.accountId}_${item.status}_${item.httpCode}`)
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
    }
    .title('课堂扫码签到')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const param = ctx.pathInfo.param as CanvasSignNavParam | undefined;
      if (param && param.qrUrl && param.qrUrl.trim() !== '') {
        this.qrUrlInput = param.qrUrl.trim();
        this.executeBatchSign(this.qrUrlInput, false);
      }
    })
  }
}
