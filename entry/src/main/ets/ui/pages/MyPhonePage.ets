import { pasteboard } from '@kit.BasicServicesKit';
import AppState from '../../core/store/AppState';
import { collectDeviceTelemetry, DeviceTelemetrySnapshot } from '../../core/tongji/DeviceTelemetry';
import { SectionTitleBar } from '../components/CommonWidgets';

@Builder
export function MyPhonePageBuilder() {
  MyPhonePage()
}

@ComponentV2
export struct MyPhonePage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local info: DeviceTelemetrySnapshot | null = null;
  @Local loading: boolean = false;

  aboutToAppear(): void {
    this.refresh();
  }

  private async refresh(): Promise<void> {
    const ctx = AppState.getHostContext();
    if (ctx === null || this.loading) {
      return;
    }
    this.loading = true;
    this.info = await collectDeviceTelemetry(ctx);
    this.loading = false;
  }

  private async copySummary(): Promise<void> {
    if (this.info === null) {
      return;
    }
    const s = this.info;
    const text = [
      `机型：${s.brand} ${s.marketName} (${s.productModel})`,
      `处理器：${s.chipName} (${s.chipSource})`,
      `系统：${s.osFullName} (API ${s.sdkApiVersion})`,
      `内存：${s.ramTierGb} GB (占用 ${s.ramUsedPercent}%)`,
      `存储：${s.storageTierLabel} (剩余 ${s.storageFreeGb})`,
      `电池：${s.batterySoc}% · ${s.batteryStatusText} · ${s.batteryTempC}℃`,
      `屏幕：${s.screenSpec}`
    ].join('\n');
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
      this.getUIContext().getPromptAction().showToast({ message: '已复制设备硬件信息' });
    } catch (_e) {
      // ignore
    }
  }

  @Builder
  metricRow(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(13.5)
        .fontColor($r('app.color.text_secondary'))
        .layoutWeight(1)
      Text(value)
        .fontSize(13.5)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .padding({ top: 7, bottom: 7 })
  }

  @Builder
  barItem(title: string, subtitle: string, pct: number) {
    Column({ space: 6 }) {
      Row() {
        Text(title)
          .fontSize(13.5)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)
        Text(subtitle)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
      }
      .width('100%')

      Progress({ value: pct, total: 100, type: ProgressType.Linear })
        .width('100%')
        .color(pct >= 85 ? $r('app.color.danger') : $r('app.color.accent'))
        .backgroundColor($r('app.color.accent_soft'))
    }
    .width('100%')
    .padding(12)
    .borderRadius(14)
    .backgroundColor($r('app.color.inner_bg'))
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 14 }) {
          if (this.info !== null) {
            // 顶部主卡片
            Column({ space: 8 }) {
              Text(`${this.info.brand} ${this.info.marketName}`)
                .fontSize(22)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
              Text(`${this.info.productModel} · ${this.info.osFullName}`)
                .fontSize(12.5)
                .fontColor('#D9FFFFFF')
              Row({ space: 8 }) {
                Text(this.info.chipName)
                  .fontSize(11.5)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .backgroundColor('#2EFFFFFF')
                  .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                  .borderRadius(999)
                Text(`${this.info.ramTierGb} GB + ${this.info.storageTierLabel}`)
                  .fontSize(11.5)
                  .fontColor('#E6FFFFFF')
                  .backgroundColor('#22FFFFFF')
                  .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                  .borderRadius(999)
                Text(`API ${this.info.sdkApiVersion}`)
                  .fontSize(11.5)
                  .fontColor('#E6FFFFFF')
                  .backgroundColor('#22FFFFFF')
                  .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                  .borderRadius(999)
              }
              .margin({ top: 4 })
            }
            .width('100%')
            .padding(20)
            .borderRadius(22)
            .alignItems(HorizontalAlign.Start)
            .linearGradient({
              angle: 135,
              colors: [['#1967D2', 0.0], ['#0B4EA2', 1.0]]
            })

            // 实时硬件遥测进度条
            Column({ space: 10 }) {
              SectionTitleBar({ title: '实时性能与资源', badge: `刷新 ${this.info.refreshedAt}` })
              this.barItem('CPU 占用率', `${this.info.cpuUsagePercent}%`, this.info.cpuUsagePercent)
              this.barItem(
                '运行内存 (RAM)',
                `可用 ${this.info.ramAvailMb} / ${this.info.ramTotalMb} MB (${this.info.ramUsedPercent}%)`,
                this.info.ramUsedPercent
              )
              this.barItem(
                '本地存储空间',
                `剩余 ${this.info.storageFreeGb} / ${this.info.storageTotalGb}`,
                this.info.storageUsedPercent
              )
              this.barItem(
                '电池状态',
                `${this.info.batterySoc}% · ${this.info.batteryStatusText} · ${this.info.batteryTempC}℃`,
                this.info.batterySoc
              )
            }
            .width('100%')
            .padding(16)
            .borderRadius(20)
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.7, color: $r('app.color.card_border') })

            // 详细规格参数
            Column({ space: 2 }) {
              SectionTitleBar({ title: '设备规格详情' })
              this.metricRow('处理器芯片', `${this.info.chipName} (${this.info.chipSource})`)
              Divider().color($r('app.color.card_border'))
              this.metricRow('指令集架构', this.info.abiList)
              Divider().color($r('app.color.card_border'))
              this.metricRow('屏幕参数', this.info.screenSpec)
              Divider().color($r('app.color.card_border'))
              this.metricRow('电池电压', `${this.info.batteryVoltageV} V`)
              if (this.info.batteryTypicalMah > 0) {
                Divider().color($r('app.color.card_border'))
                this.metricRow('典型电池容量', `${this.info.batteryTypicalMah} mAh`)
              }
            }
            .width('100%')
            .padding(16)
            .borderRadius(20)
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 0.7, color: $r('app.color.card_border') })

            Row({ space: 10 }) {
              Button(this.loading ? '刷新中...' : '重新采样')
                .layoutWeight(1)
                .height(44)
                .fontColor(Color.White)
                .backgroundColor($r('app.color.accent'))
                .onClick(() => { this.refresh(); })
              Button('复制参数')
                .layoutWeight(1)
                .height(44)
                .fontColor($r('app.color.accent'))
                .backgroundColor($r('app.color.accent_soft'))
                .onClick(() => { this.copySummary(); })
            }
            .width('100%')
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 28 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
      .scrollBar(BarState.Off)
    }
    .title('我的手机')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
