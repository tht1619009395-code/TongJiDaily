import { common } from '@kit.AbilityKit';
import { display } from '@kit.ArkUI';
import { batteryInfo, deviceInfo, pasteboard } from '@kit.BasicServicesKit';
import { statfs, storageStatistics } from '@kit.CoreFileKit';
import { hidebug } from '@kit.PerformanceAnalysisKit';
import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import {
  DeviceHardwareSpec,
  formatBytesGb,
  formatKbGb,
  resolveDeviceSpec,
  snapRamTierGb,
  snapStorageTierLabel
} from '../utils/tongji/HuaweiDeviceSpecs';

@Builder
export function MyPhoneBuilder(_name: string, _param?: Object) {
  MyPhonePage();
}

interface PhoneTelemetry {
  brand: string;
  marketName: string;
  productModel: string;
  hardwareModel: string;
  deviceType: string;
  deviceColor: string;
  abiList: string;
  osName: string;
  displayVersion: string;
  osFullName: string;
  sdkApiVersion: number;
  securityPatchTag: string;
  kernelVersion: string;
  performanceLevelText: string;
  rawChipType: string;
  spec: DeviceHardwareSpec;
  cpuUsagePercent: number;
  ramTierGb: number;
  ramTotalKb: number;
  ramAvailableKb: number;
  ramUsedPercent: number;
  storageTierLabel: string;
  storageTotalBytes: number;
  storageFreeBytes: number;
  storageUsedPercent: number;
  batterySoc: number;
  chargingStatusText: string;
  pluggedTypeText: string;
  healthStatusText: string;
  batteryTempC: number;
  batteryVoltageV: number;
  batteryCurrentMa: number;
  batteryTechnology: string;
  screenResolution: string;
  screenDpi: number;
  screenRefreshRate: number;
  refreshedAt: string;
}

function formatChargeState(state: batteryInfo.BatteryChargeState): string {
  switch (state) {
    case batteryInfo.BatteryChargeState.ENABLE:
      return '正在充电';
    case batteryInfo.BatteryChargeState.FULL:
      return '已充满';
    case batteryInfo.BatteryChargeState.DISABLE:
      return '未在充电';
    default:
      return '放电中';
  }
}

function formatPluggedType(plugged: batteryInfo.BatteryPluggedType): string {
  switch (plugged) {
    case batteryInfo.BatteryPluggedType.AC:
      return '交流电源 (AC)';
    case batteryInfo.BatteryPluggedType.USB:
      return 'USB 电源';
    case batteryInfo.BatteryPluggedType.WIRELESS:
      return '无线充电';
    default:
      return '电池供电';
  }
}

function formatHealthStatus(health: batteryInfo.BatteryHealthState): string {
  switch (health) {
    case batteryInfo.BatteryHealthState.GOOD:
      return '良好';
    case batteryInfo.BatteryHealthState.OVERHEAT:
      return '温度偏高';
    case batteryInfo.BatteryHealthState.OVERVOLTAGE:
      return '电压偏高';
    case batteryInfo.BatteryHealthState.COLD:
      return '温度偏低';
    case batteryInfo.BatteryHealthState.DEAD:
      return '电池衰减';
    default:
      return '正常';
  }
}

function formatDeviceTypeLabel(rawType: string): string {
  switch ((rawType || '').toLowerCase()) {
    case 'phone':
      return '智能手机';
    case 'tablet':
      return '平板电脑';
    case '2in1':
      return '二合一设备';
    case 'wearable':
      return '穿戴设备';
    default:
      return rawType || 'HarmonyOS 设备';
  }
}

function formatNowClock(): string {
  const now = new Date();
  const hh = now.getHours().toString().padStart(2, '0');
  const mm = now.getMinutes().toString().padStart(2, '0');
  const ss = now.getSeconds().toString().padStart(2, '0');
  return `${hh}:${mm}:${ss}`;
}

@Component
struct MyPhonePage {
  private context = this.getUIContext();
  pathStack: NavPathStack = new NavPathStack();
  @State info: PhoneTelemetry | null = null;
  @State refreshing: boolean = false;

  aboutToAppear(): void {
    this.collectTelemetry();
  }

  private accentColor(): string {
    if (BackgroundImage.darkMode && BackgroundImage.themeColor === 0) {
      return '#5CA4FF';
    }
    return presetColor[BackgroundImage.themeColor].accentColor;
  }

  private collectTelemetry(): void {
    this.refreshing = true;
    const brand = deviceInfo.brand || 'HUAWEI';
    const marketName = deviceInfo.marketName || deviceInfo.productModel || 'HarmonyOS 设备';
    const productModel = deviceInfo.productModel || '--';
    const hardwareModel = deviceInfo.hardwareModel || '--';
    const devType = formatDeviceTypeLabel(deviceInfo.deviceType);
    const abiList = deviceInfo.abiList || 'arm64-v8a';
    const osName = deviceInfo.distributionOSName || 'HarmonyOS';
    const displayVersion = deviceInfo.displayVersion || deviceInfo.distributionOSVersion || '--';
    const osFullName = deviceInfo.osFullName || '--';
    const sdkApiVersion = deviceInfo.sdkApiVersion || 0;
    const securityPatchTag = deviceInfo.securityPatchTag || '--';

    // API 19+ / 21+ / 26+ 安全读取，确保旧版 API 18-20 设备零崩溃
    let rawChipType = '';
    try {
      if (sdkApiVersion >= 21 && deviceInfo.chipType) {
        rawChipType = deviceInfo.chipType;
      }
    } catch (_e) {
      rawChipType = '';
    }

    let deviceColor = '';
    try {
      if (sdkApiVersion >= 26 && deviceInfo.deviceColor) {
        deviceColor = deviceInfo.deviceColor;
      }
    } catch (_e) {
      deviceColor = '';
    }

    let kernelVersion = '';
    try {
      if (sdkApiVersion >= 26 && deviceInfo.kernelVersion) {
        kernelVersion = deviceInfo.kernelVersion;
      }
    } catch (_e) {
      kernelVersion = '';
    }

    let performanceLevelText = '标准级';
    try {
      if (sdkApiVersion >= 19) {
        const level = deviceInfo.performanceClass;
        if (level === deviceInfo.PerformanceClassLevel.CLASS_LEVEL_HIGH) {
          performanceLevelText = '旗舰高性能 (High)';
        } else if (level === deviceInfo.PerformanceClassLevel.CLASS_LEVEL_MEDIUM) {
          performanceLevelText = '均衡性能 (Medium)';
        } else if (level === deviceInfo.PerformanceClassLevel.CLASS_LEVEL_LOW) {
          performanceLevelText = '入门能效 (Low)';
        }
      }
    } catch (_e) {
      performanceLevelText = '--';
    }

    // 系统内存（实时读取 /proc/meminfo）
    let ramTotalKb = 0;
    let ramAvailableKb = 0;
    try {
      const memInfo = hidebug.getSystemMemInfo();
      ramTotalKb = Number(memInfo.totalMem);
      ramAvailableKb = Number(memInfo.availableMem > 0n ? memInfo.availableMem : memInfo.freeMem);
    } catch (err) {
      console.error(`getSystemMemInfo failed: ${JSON.stringify(err)}`);
    }
    const ramTierGb = snapRamTierGb(ramTotalKb);
    const ramUsedPercent = ramTotalKb > 0
      ? Math.max(0, Math.min(100, Math.round(((ramTotalKb - ramAvailableKb) / ramTotalKb) * 100)))
      : 0;

    // CPU 实时占用率
    let cpuUsagePercent = -1;
    try {
      const rawUsage = hidebug.getSystemCpuUsage();
      if (Number.isFinite(rawUsage) && rawUsage >= 0) {
        cpuUsagePercent = Math.min(100, Math.round(rawUsage <= 1 ? rawUsage * 100 : rawUsage));
      }
    } catch (_e) {
      cpuUsagePercent = -1;
    }

    // 机身存储空间
    let storageTotalBytes = 0;
    let storageFreeBytes = 0;
    try {
      storageTotalBytes = storageStatistics.getTotalSizeSync();
      storageFreeBytes = storageStatistics.getFreeSizeSync();
    } catch (_e) {
      try {
        const host = this.context.getHostContext() as common.UIAbilityContext;
        storageTotalBytes = statfs.getTotalSizeSync(host.filesDir);
        storageFreeBytes = statfs.getFreeSizeSync(host.filesDir);
      } catch (err2) {
        console.error(`statfs fallback failed: ${JSON.stringify(err2)}`);
      }
    }
    const storageTierLabel = snapStorageTierLabel(storageTotalBytes);
    const storageUsedPercent = storageTotalBytes > 0
      ? Math.max(0, Math.min(100, Math.round(((storageTotalBytes - storageFreeBytes) / storageTotalBytes) * 100)))
      : 0;

    // 电池实时遥测
    let batterySoc = 0;
    let chargingStatusText = '--';
    let pluggedTypeText = '--';
    let healthStatusText = '--';
    let batteryTempC = 0;
    let batteryVoltageV = 0;
    let batteryCurrentMa = 0;
    let batteryTechnology = 'Li-ion';
    try {
      batterySoc = batteryInfo.batterySOC;
      chargingStatusText = formatChargeState(batteryInfo.chargingStatus);
      pluggedTypeText = formatPluggedType(batteryInfo.pluggedType);
      healthStatusText = formatHealthStatus(batteryInfo.healthStatus);
      batteryTempC = Number((batteryInfo.batteryTemperature / 10).toFixed(1));
      batteryVoltageV = Number((batteryInfo.voltage / 1000000).toFixed(2));
      batteryCurrentMa = batteryInfo.nowCurrent;
      batteryTechnology = batteryInfo.technology || 'Li-poly';
    } catch (err) {
      console.error(`batteryInfo read failed: ${JSON.stringify(err)}`);
    }

    // 屏幕参数
    let screenResolution = '--';
    let screenDpi = 0;
    let screenRefreshRate = 0;
    try {
      const disp = display.getDefaultDisplaySync();
      screenResolution = `${disp.width} × ${disp.height} px`;
      screenDpi = Math.round(disp.densityDPI);
      screenRefreshRate = Math.round(disp.refreshRate);
    } catch (err) {
      console.error(`display read failed: ${JSON.stringify(err)}`);
    }

    const spec = resolveDeviceSpec(marketName, productModel, rawChipType, ramTierGb);

    this.info = {
      brand,
      marketName,
      productModel,
      hardwareModel,
      deviceType: devType,
      deviceColor,
      abiList,
      osName,
      displayVersion,
      osFullName,
      sdkApiVersion,
      securityPatchTag,
      kernelVersion,
      performanceLevelText,
      rawChipType,
      spec,
      cpuUsagePercent,
      ramTierGb,
      ramTotalKb,
      ramAvailableKb,
      ramUsedPercent,
      storageTierLabel,
      storageTotalBytes,
      storageFreeBytes,
      storageUsedPercent,
      batterySoc,
      chargingStatusText,
      pluggedTypeText,
      healthStatusText,
      batteryTempC,
      batteryVoltageV,
      batteryCurrentMa,
      batteryTechnology,
      screenResolution,
      screenDpi,
      screenRefreshRate,
      refreshedAt: formatNowClock()
    };
    this.refreshing = false;
  }

  private copySpecSummary(): void {
    if (!this.info) {
      return;
    }
    const d = this.info;
    const lines: string[] = [
      `设备型号：${d.marketName} (${d.productModel})`,
      `处理器：${d.spec.chipName}${d.rawChipType !== '' ? ` [系统标识: ${d.rawChipType}]` : ''}`,
      `运行内存：${d.ramTierGb > 0 ? `${d.ramTierGb} GB` : '--'}（实测 ${formatKbGb(d.ramTotalKb)}，可用 ${formatKbGb(d.ramAvailableKb)}）`,
      `机身存储：${d.storageTierLabel}（分区总计 ${formatBytesGb(d.storageTotalBytes)}，剩余 ${formatBytesGb(d.storageFreeBytes)}）`,
      `电池信息：${d.spec.batteryTypicalMah > 0 ? `${d.spec.batteryTypicalMah} mAh 典型值 · ` : ''}当前 ${d.batterySoc}% · ${d.chargingStatusText} · ${d.batteryTempC}°C`,
      `屏幕规格：${d.screenResolution}${d.screenRefreshRate > 0 ? ` · ${d.screenRefreshRate} Hz` : ''}${d.screenDpi > 0 ? ` · ${d.screenDpi} DPI` : ''}`,
      `系统版本：${d.osName} ${d.displayVersion} (API ${d.sdkApiVersion})`
    ];
    try {
      const pasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, lines.join('\n'));
      pasteboard.getSystemPasteboard().setDataSync(pasteData);
      this.context.getPromptAction().showToast({
        message: $r('app.string.my_phone_copied_toast'),
        duration: 2000
      });
    } catch (err) {
      console.error(`copySpecSummary failed: ${JSON.stringify(err)}`);
    }
  }

  @Builder
  QuickSpecTile(label: string, value: string, sub: string) {
    Column({ space: 4 }) {
      Text(label)
        .fontSize(11)
        .fontColor($r('app.color.transparent_text'))
      Text(value)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.normal_text'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(sub)
        .fontSize(11)
        .fontColor(this.accentColor())
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .alignItems(HorizontalAlign.Start)
    .layoutWeight(1)
    .padding(12)
    .borderRadius(14)
    .backgroundColor($r('app.color.help_context'))
    .border({ width: 0.6, color: $r('app.color.grid_border') })
  }

  @Builder
  SpecRow(label: string, value: string, highlight: boolean = false) {
    Row() {
      Text(label)
        .fontSize(13)
        .fontColor($r('app.color.transparent_text'))
        .flexShrink(0)
      Blank()
      Text(value)
        .fontSize(13)
        .fontWeight(highlight ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(highlight ? this.accentColor() : $r('app.color.normal_text'))
        .textAlign(TextAlign.End)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
        .margin({ left: 12 })
    }
    .width('100%')
    .padding({ top: 7, bottom: 7 })
  }

  @Builder
  SectionCardHeader(title: string, badge: string) {
    Row() {
      Row({ space: 6 }) {
        Column()
          .width(3.5)
          .height(14)
          .borderRadius(2)
          .backgroundColor(this.accentColor())
        Text(title)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.normal_text'))
      }
      Blank()
      if (badge !== '') {
        Text(badge)
          .fontSize(11)
          .fontColor(this.accentColor())
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .borderRadius(999)
          .backgroundColor($r('app.color.list_item_count_background'))
      }
    }
    .width('100%')
    .margin({ bottom: 8 })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        Scroll() {
          Column({ space: 14 }) {
            if (this.info) {
              // 1. 顶部设备概览英雄卡
              Column({ space: 14 }) {
                Row({ space: 12 }) {
                  Stack() {
                    Image($r('app.media.mobile'))
                      .width(28)
                      .height(28)
                      .fillColor(this.accentColor())
                      .draggable(false)
                  }
                  .width(54)
                  .height(54)
                  .borderRadius(16)
                  .backgroundColor($r('app.color.list_item_count_background'))

                  Column({ space: 4 }) {
                    Row({ space: 6 }) {
                      Text(this.info.brand.toUpperCase())
                        .fontSize(11)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.accentColor())
                        .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                        .borderRadius(6)
                        .backgroundColor($r('app.color.list_item_count_background'))
                      Text(this.info.productModel)
                        .fontSize(12)
                        .fontColor($r('app.color.transparent_text'))
                      if (this.info.deviceColor !== '') {
                        Text(this.info.deviceColor)
                          .fontSize(11)
                          .fontColor($r('app.color.transparent_text'))
                      }
                    }

                    Text(this.info.marketName)
                      .fontSize(20)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.normal_text'))
                      .maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })

                    Text(`${this.info.osName} · API ${this.info.sdkApiVersion} · 更新于 ${this.info.refreshedAt}`)
                      .fontSize(11)
                      .fontColor($r('app.color.transparent_text'))
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                }
                .width('100%')

                // 2x2 核心硬件参数速览
                Column({ space: 10 }) {
                  Row({ space: 10 }) {
                    this.QuickSpecTile(
                      '处理器',
                      this.info.spec.chipName,
                      this.info.cpuUsagePercent >= 0
                        ? `实时负载 ${this.info.cpuUsagePercent}%`
                        : this.info.abiList
                    )
                    this.QuickSpecTile(
                      '运行内存',
                      this.info.ramTierGb > 0 ? `${this.info.ramTierGb} GB` : formatKbGb(this.info.ramTotalKb),
                      `可用 ${formatKbGb(this.info.ramAvailableKb)}`
                    )
                  }
                  .width('100%')

                  Row({ space: 10 }) {
                    this.QuickSpecTile(
                      '机身存储',
                      this.info.storageTierLabel,
                      `剩余 ${formatBytesGb(this.info.storageFreeBytes)}`
                    )
                    this.QuickSpecTile(
                      '电池容量',
                      this.info.spec.batteryTypicalMah > 0 ? `${this.info.spec.batteryTypicalMah} mAh` : `${this.info.batterySoc}%`,
                      `当前 ${this.info.batterySoc}% · ${this.info.batteryTempC}°C`
                    )
                  }
                  .width('100%')
                }
                .width('100%')
              }
              .width('100%')
              .padding(16)
              .borderRadius(20)
              .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
              .backgroundColor(BackgroundImage.cardBgColor)
              .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })

              // 2. 处理器与性能卡片
              Column() {
                this.SectionCardHeader(
                  '处理器与性能',
                  this.info.spec.chipSource === 'system' ? '系统接口直出' : (this.info.spec.chipSource === 'matched' ? '机型库识别' : '基础识别')
                )
                this.SpecRow('处理器型号', this.info.spec.chipName, true)
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('芯片说明', this.info.spec.chipDetail)
                if (this.info.rawChipType !== '') {
                  Divider().color($r('app.color.grid_border'))
                  this.SpecRow('系统芯片标识', this.info.rawChipType)
                }
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('CPU 指令集架构', this.info.abiList)
                if (this.info.cpuUsagePercent >= 0) {
                  Divider().color($r('app.color.grid_border'))
                  this.SpecRow('系统实时 CPU 占用', `${this.info.cpuUsagePercent}%`)
                }
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('鸿蒙性能分级', this.info.performanceLevelText)
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('主板硬件代号', this.info.hardwareModel)
              }
              .width('100%')
              .padding(16)
              .borderRadius(20)
              .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
              .backgroundColor(BackgroundImage.cardBgColor)
              .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })

              // 3. 内存与存储可视化卡片
              Column({ space: 12 }) {
                this.SectionCardHeader('内存与存储', '实时监控')

                // RAM 进度条
                Column({ space: 6 }) {
                  Row() {
                    Text(`运行内存 (RAM) · ${this.info.ramTierGb > 0 ? `标称 ${this.info.ramTierGb} GB` : '实时读取'}`)
                      .fontSize(13)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.normal_text'))
                    Blank()
                    Text(`已用 ${this.info.ramUsedPercent}%`)
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.accentColor())
                  }
                  .width('100%')

                  Progress({ value: this.info.ramUsedPercent, total: 100, type: ProgressType.Linear })
                    .width('100%')
                    .height(6)
                    .color(this.accentColor())
                    .backgroundColor($r('app.color.help_context'))
                    .style({ strokeWidth: 6, strokeRadius: 3 })

                  Row() {
                    Text(`系统可见总计 ${formatKbGb(this.info.ramTotalKb)}`)
                      .fontSize(11)
                      .fontColor($r('app.color.transparent_text'))
                    Blank()
                    Text(`当前可用 ${formatKbGb(this.info.ramAvailableKb)}`)
                      .fontSize(11)
                      .fontColor($r('app.color.transparent_text'))
                  }
                  .width('100%')
                }
                .width('100%')
                .padding(12)
                .borderRadius(14)
                .backgroundColor($r('app.color.help_context'))

                // ROM 进度条
                Column({ space: 6 }) {
                  Row() {
                    Text(`机身存储 (ROM) · 标称 ${this.info.storageTierLabel}`)
                      .fontSize(13)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.normal_text'))
                    Blank()
                    Text(`已用 ${this.info.storageUsedPercent}%`)
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.accentColor())
                  }
                  .width('100%')

                  Progress({ value: this.info.storageUsedPercent, total: 100, type: ProgressType.Linear })
                    .width('100%')
                    .height(6)
                    .color(this.info.storageUsedPercent >= 88 ? $r('app.color.red') : '#16A34A')
                    .backgroundColor($r('app.color.grid_background'))
                    .style({ strokeWidth: 6, strokeRadius: 3 })

                  Row() {
                    Text(`用户分区总计 ${formatBytesGb(this.info.storageTotalBytes)}`)
                      .fontSize(11)
                      .fontColor($r('app.color.transparent_text'))
                    Blank()
                    Text(`剩余可用 ${formatBytesGb(this.info.storageFreeBytes)}`)
                      .fontSize(11)
                      .fontColor($r('app.color.transparent_text'))
                  }
                  .width('100%')
                }
                .width('100%')
                .padding(12)
                .borderRadius(14)
                .backgroundColor($r('app.color.help_context'))
              }
              .width('100%')
              .padding(16)
              .borderRadius(20)
              .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
              .backgroundColor(BackgroundImage.cardBgColor)
              .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })

              // 4. 电池与充电遥测卡片
              Column() {
                this.SectionCardHeader('电池与充电', `${this.info.batterySoc}% · ${this.info.chargingStatusText}`)

                Progress({ value: Math.max(0, Math.min(100, this.info.batterySoc)), total: 100, type: ProgressType.Linear })
                  .width('100%')
                  .height(6)
                  .color(this.info.batterySoc <= 20 ? $r('app.color.red') : '#16A34A')
                  .backgroundColor($r('app.color.help_context'))
                  .style({ strokeWidth: 6, strokeRadius: 3 })
                  .margin({ bottom: 8 })

                if (this.info.spec.batteryTypicalMah > 0) {
                  this.SpecRow('标称电池容量（典型值）', `${this.info.spec.batteryTypicalMah} mAh`, true)
                  Divider().color($r('app.color.grid_border'))
                }
                if (this.info.spec.chargingSpec !== '') {
                  this.SpecRow('参考快充规格', this.info.spec.chargingSpec)
                  Divider().color($r('app.color.grid_border'))
                }
                this.SpecRow('供电方式', this.info.pluggedTypeText)
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('电池健康状态', this.info.healthStatusText)
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('实时电池温度', `${this.info.batteryTempC} °C`)
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('实时电池电压', `${this.info.batteryVoltageV} V`)
                if (this.info.batteryCurrentMa !== 0) {
                  Divider().color($r('app.color.grid_border'))
                  this.SpecRow('实时电流', `${this.info.batteryCurrentMa} mA`)
                }
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('电芯类型', this.info.batteryTechnology)
              }
              .width('100%')
              .padding(16)
              .borderRadius(20)
              .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
              .backgroundColor(BackgroundImage.cardBgColor)
              .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })

              // 5. 屏幕与系统详情卡片
              Column() {
                this.SectionCardHeader('屏幕与系统', this.info.deviceType)
                this.SpecRow('屏幕分辨率', this.info.screenResolution)
                Divider().color($r('app.color.grid_border'))
                this.SpecRow(
                  '刷新率 / 像素密度',
                  `${this.info.screenRefreshRate > 0 ? `${this.info.screenRefreshRate} Hz` : '--'} · ${this.info.screenDpi > 0 ? `${this.info.screenDpi} DPI` : '--'}`
                )
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('系统构建版本', this.info.displayVersion)
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('OS 完整标识', this.info.osFullName)
                if (this.info.kernelVersion !== '') {
                  Divider().color($r('app.color.grid_border'))
                  this.SpecRow('系统内核', this.info.kernelVersion)
                }
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('SDK API 等级', `API ${this.info.sdkApiVersion}`)
                Divider().color($r('app.color.grid_border'))
                this.SpecRow('安全补丁级别', this.info.securityPatchTag)
              }
              .width('100%')
              .padding(16)
              .borderRadius(20)
              .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
              .backgroundColor(BackgroundImage.cardBgColor)
              .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })

              Text('注：实时内存、存储、电量、温度与电压均通过 HarmonyOS 系统接口实时读取；处理器与电池典型值优先读取系统接口，并结合华为机型硬件库补全展示。')
                .fontSize(11)
                .lineHeight(17)
                .fontColor($r('app.color.transparent_text'))
                .padding({ left: 6, right: 6, bottom: 20 })
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 62, bottom: 24 })
        }
        .width('100%')
        .height('100%')
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: false })
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        // 顶部浮动导航栏（返回 + 标题 + 刷新 + 复制参数）
        Row({ space: 8 }) {
          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.close'))
              .width(22)
              .height(22)
              .draggable(false)
          }
          .width(40)
          .height(40)
          .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
          .backgroundColor(BackgroundImage.cardBgColor)
          .onClick(() => {
            this.pathStack.pop();
          })

          Text($r('app.string.my_phone_setting'))
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.normal_text'))
            .layoutWeight(1)
            .margin({ left: 4 })

          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.refresh'))
              .width(20)
              .height(20)
              .draggable(false)
          }
          .width(40)
          .height(40)
          .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
          .backgroundColor(BackgroundImage.cardBgColor)
          .onClick(() => {
            this.collectTelemetry();
            this.context.getPromptAction().showToast({
              message: $r('app.string.my_phone_refreshed_toast'),
              duration: 1500
            });
          })

          Button($r('app.string.my_phone_copy_btn'))
            .height(36)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.accentColor())
            .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
            .backgroundColor(BackgroundImage.cardBgColor)
            .border({ width: 0.6, color: $r('app.color.grid_border') })
            .borderRadius(18)
            .padding({ left: 12, right: 12 })
            .onClick(() => {
              this.copySpecSummary();
            })
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      }
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
    .hideTitleBar(true)
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}
