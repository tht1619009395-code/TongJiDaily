import { common } from '@kit.AbilityKit';
import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import {
  CanvasAccountFull,
  CanvasSignItemResult,
  CanvasSignNavParam,
  generateId
} from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import { signBatchAccounts, validateCanvasQrUrl } from '../../core/canvas/CanvasClient';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { GlassIconButton, ImmersiveTopBar, MascotEmptyView, SectionTitleBar } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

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
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
    } catch (_e) { /* ignore */ }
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

  private failedCount(): number {
    return this.results.length - this.positiveCount();
  }

  private async copyReport(): Promise<void> {
    if (this.results.length === 0) {
      return;
    }
    const lines: string[] = [
      `【同济绳网 Canvas 批量签到汇总】(${this.positiveCount()}/${this.results.length} 成功)`
    ];
    for (let i = 0; i < this.results.length; i++) {
      const r = this.results[i];
      lines.push(`• ${r.displayName}：${r.label} (${r.detail})`);
    }
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, lines.join('\n'));
      await pasteboard.getSystemPasteboard().setData(data);
      this.toast('已复制签到结果汇总');
    } catch (_e) { /* ignore */ }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        AtmosphereBackdrop()

        Column() {
          ImmersiveTopBar({
            title: '课堂扫码签到',
            onBack: () => { this.pathStack.pop(); }
          })

          Scroll() {
          Column({ space: 14 }) {
            // 扫码与手动输入液态玻璃卡
            LiquidGlassCard({ cardRadius: 22, cardPadding: 16, variant: 'hero' }) {
              Column({ space: 11 }) {
                Row({ space: 10 }) {
                  Column() {
                    SymbolGlyph($r('sys.symbol.qrcode')).fontSize(24).fontColor([$r('app.color.accent')])
                  }
                  .width(42)
                  .height(42)
                  .borderRadius(13)
                  .backgroundColor($r('app.color.card_bg'))
                  .justifyContent(FlexAlign.Center)

                  Column({ space: 2 }) {
                    Text(`并发无状态签到（已选 ${AppState.canvasAccounts.filter(a => a.selected).length} 账号）`)
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                    Text('支持相机实时扫码、相册选图识码或粘贴签到链接')
                      .fontSize(11.5)
                      .fontColor('#E6FFFFFF')
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')

                Button() {
                  Row({ space: 8 }) {
                    SymbolGlyph($r('sys.symbol.line_viewfinder'))
                      .fontSize(18)
                      .fontColor([AppState.isDark ? Color.White : $r('app.color.accent')])
                    Text(this.isRunning ? '正在并发签到...' : '调用鸿蒙原生扫码（支持相册）')
                      .fontSize(14.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(AppState.isDark ? Color.White : $r('app.color.accent'))
                  }
                }
                .width('100%')
                .height(46)
                .backgroundColor(AppState.isDark ? '#2563EB' : '#F5FFFFFF')
                .borderRadius(14)
                .enabled(!this.isRunning)
                .onClick(() => { this.startScan(); })

                Row({ space: 8 }) {
                  TextInput({ text: this.qrUrlInput, placeholder: '或手动粘贴 Canvas 签到链接' })
                    .placeholderColor('#CCFFFFFF')
                    .fontColor(Color.White)
                    .backgroundColor('#2BFFFFFF')
                    .layoutWeight(1)
                    .onChange((v: string) => { this.qrUrlInput = v; })
                  Button('执行')
                    .height(40)
                    .fontColor(Color.White)
                    .backgroundColor('#40FFFFFF')
                    .enabled(!this.isRunning)
                    .onClick(() => { this.executeBatchSign(this.qrUrlInput, false); })
                }
                .width('100%')

                if (this.isRunning) {
                  Progress({ value: 50, total: 100, type: ProgressType.Linear })
                    .width('100%')
                    .color(Color.White)
                }
              }
              .width('100%')
            }

            // 签到结果列表
            LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
              Column({ space: 10 }) {
                SectionTitleBar({
                  title: '并发执行结果',
                  badge: this.results.length > 0 ? `${this.positiveCount()}/${this.results.length} 成功` : '',
                  symbol: $r('sys.symbol.checkmark')
                })

                if (this.results.length === 0) {
                  MascotEmptyView({ message: '点击上方扫码按钮，即可对所有已选账号无状态并发签到~' })
                } else {
                  // 绿/红堆叠进度条
                  Row() {
                    if (this.positiveCount() > 0) {
                      Column()
                        .height(8)
                        .layoutWeight(this.positiveCount())
                        .backgroundColor($r('app.color.success'))
                    }
                    if (this.failedCount() > 0) {
                      Column()
                        .height(8)
                        .layoutWeight(this.failedCount())
                        .backgroundColor($r('app.color.danger'))
                    }
                  }
                  .width('100%')
                  .borderRadius(999)
                  .clip(true)

                  Row({ space: 8 }) {
                    if (this.failedCount() > 0) {
                      GlassIconButton({
                        symbol: $r('sys.symbol.arrow_clockwise'),
                        label: `仅重试失败 (${this.failedCount()})`,
                        tint: $r('app.color.warning'),
                        bgColor: $r('app.color.warning_soft'),
                        btnHeight: 34,
                        onTap: () => {
                          this.executeBatchSign(this.lastQrUrl || this.qrUrlInput, true);
                        }
                      })
                    }
                    GlassIconButton({
                      symbol: $r('sys.symbol.doc'),
                      label: '复制汇总',
                      btnHeight: 34,
                      onTap: () => { this.copyReport(); }
                    })
                  }
                  .width('100%')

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
                    .backgroundColor(AppState.isDark ? '#2B1A263C' : '#94FFFFFF')
                  }, (item: CanvasSignItemResult) => `res_${item.accountId}_${item.status}_${item.httpCode}`)
                }
              }
              .width('100%')
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: AppState.bottomInsetVp + 28 })
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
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
      const param = ctx.pathInfo.param as CanvasSignNavParam | undefined;
      if (param && param.qrUrl && param.qrUrl.trim() !== '') {
        this.qrUrlInput = param.qrUrl.trim();
        this.executeBatchSign(this.qrUrlInput, false);
      }
    })
  }
}
