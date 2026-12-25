import { pasteboard } from '@kit.BasicServicesKit';
import AppState from '../../core/store/AppState';
import {
  collectDeviceTelemetry,
  DeviceTelemetrySnapshot,
  formatEnthusiastReport,
  TelemetryCameraItem,
  TelemetrySensorItem
} from '../../core/tongji/DeviceTelemetry';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { ImmersiveTopBar, SectionTitleBar } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

@Builder
export function MyPhonePageBuilder() {
  MyPhonePage()
}

@ComponentV2
export struct MyPhonePage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local info: DeviceTelemetrySnapshot | null = null;
  @Local loading: boolean = false;
  @Local liveMonitor: boolean = false;
  @Local showAllSensors: boolean = false;
  private liveTimerId: number = -1;

  aboutToAppear(): void {
    this.refresh();
  }

  aboutToDisappear(): void {
    this.stopLiveMonitor();
  }

  private stopLiveMonitor(): void {
    if (this.liveTimerId !== -1) {
      clearInterval(this.liveTimerId);
      this.liveTimerId = -1;
    }
    this.liveMonitor = false;
  }

  private toggleLiveMonitor(enable: boolean): void {
    if (enable) {
      this.liveMonitor = true;
      this.refresh();
      this.liveTimerId = setInterval(() => {
        this.refresh();
      }, 2000);
    } else {
      this.stopLiveMonitor();
    }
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
    const text = formatEnthusiastReport(this.info);
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
      this.getUIContext().getPromptAction().showToast({ message: '已复制完整极客硬件参数报告' });
    } catch (_e) { /* ignore */ }
  }

  @Builder
  kvRow(label: string, value: string, highlight: boolean = false) {
    Row({ space: 10 }) {
      Text(label)
        .fontSize(12.5)
        .fontColor($r('app.color.text_secondary'))
        .flexShrink(0)
      Text(value || '--')
        .fontSize(12.5)
        .fontWeight(highlight ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(highlight ? $r('app.color.accent') : $r('app.color.text_primary'))
        .textAlign(TextAlign.End)
        .layoutWeight(1)
        .copyOption(CopyOptions.LocalDevice)
    }
    .width('100%')
    .padding({ top: 7, bottom: 7 })
  }

  private deviceHeadline(info: DeviceTelemetrySnapshot): string {
    const brand = (info.brand || '').trim();
    const market = (info.marketName || '').trim();
    if (brand === '') {
      return market;
    }
    if (market.toLowerCase().startsWith(brand.toLowerCase())) {
      return market;
    }
    return `${brand} ${market}`;
  }

  @Builder
  barItem(title: string, subtitle: string, pct: number, warn: boolean = false, highIsWarn: boolean = true, customColor?: ResourceColor) {
    Column({ space: 6 }) {
      Row() {
        Text(title)
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)
        Text(subtitle)
          .fontSize(11.5)
          .fontColor(warn ? $r('app.color.danger') : $r('app.color.text_secondary'))
      }
      .width('100%')

      Progress({ value: pct, total: 100, type: ProgressType.Linear })
        .width('100%')
        .color(customColor !== undefined
          ? customColor
          : ((warn || (highIsWarn && pct >= 85)) ? $r('app.color.danger') : $r('app.color.accent')))
        .backgroundColor($r('app.color.accent_soft'))
    }
    .width('100%')
    .padding(11)
    .borderRadius(13)
    .backgroundColor(AppState.isDark ? '#2B1A263C' : '#94FFFFFF')
  }

  @Builder
  statPill(label: string, value: string) {
    Column({ space: 3 }) {
      Text(value)
        .fontSize(13.5)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(label)
        .fontSize(10.5)
        .fontColor($r('app.color.text_secondary'))
        .maxLines(1)
    }
    .layoutWeight(1)
    .padding({ top: 10, bottom: 10, left: 6, right: 6 })
    .borderRadius(13)
    .backgroundColor(AppState.isDark ? '#2B1A263C' : '#94FFFFFF')
    .alignItems(HorizontalAlign.Center)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        AtmosphereBackdrop()

        Column() {
          ImmersiveTopBar({
            title: '我的手机 · 极客遥测',
            rightSymbol: $r('sys.symbol.arrow_clockwise'),
            onBack: () => { this.pathStack.pop(); },
            onRightTap: () => { this.refresh(); }
          })

          Scroll() {
          Column({ space: 14 }) {
            if (this.info !== null) {
              // 1. 顶部旗舰总览液态玻璃英雄卡
              LiquidGlassCard({ cardRadius: 24, cardPadding: 18, variant: 'hero' }) {
                Column({ space: 8 }) {
                  Row({ space: 10 }) {
                    Column() {
                      SymbolGlyph($r('sys.symbol.phone')).fontSize(24).fontColor([$r('app.color.accent')])
                    }
                    .width(44)
                    .height(44)
                    .borderRadius(14)
                    .backgroundColor($r('app.color.card_bg'))
                    .justifyContent(FlexAlign.Center)

                    Column({ space: 3 }) {
                      Text(this.deviceHeadline(this.info))
                        .fontSize(20)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(Color.White)
                      Text(`${this.info.productModel} · ${this.info.distributionOSName} ${this.info.distributionOSVersion}`)
                        .fontSize(12)
                        .fontColor('#E6FFFFFF')
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Text(this.info.sdkApiLabel)
                      .fontSize(10.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                      .backgroundColor('#33FFFFFF')
                      .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                      .borderRadius(999)
                  }
                  .width('100%')

                  Row({ space: 7 }) {
                    Text(this.info.chipName)
                      .fontSize(11.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                      .backgroundColor('#2EFFFFFF')
                      .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                      .borderRadius(999)
                    Text(`${this.info.ramTierGb} GB + ${this.info.storageTierLabel}`)
                      .fontSize(11.5)
                      .fontColor('#F0FFFFFF')
                      .backgroundColor('#24FFFFFF')
                      .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                      .borderRadius(999)
                    if (this.info.deviceColor !== '--') {
                      Text(this.info.deviceColor)
                        .fontSize(11)
                        .fontColor('#F0FFFFFF')
                        .backgroundColor('#24FFFFFF')
                        .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                        .borderRadius(999)
                    }
                  }
                  .width('100%')

                  Text(`已连续运行 ${this.info.uptimeStartup} · 累计开机 ${this.info.bootCount} 次 · 采样 ${this.info.refreshedAt}`)
                    .fontSize(11)
                    .fontColor('#D9FFFFFF')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              // 实时监控开关条
              LiquidGlassCard({ cardRadius: 20, cardPadding: { left: 16, right: 14, top: 10, bottom: 10 }, variant: 'thin' }) {
                Row({ space: 10 }) {
                  SymbolGlyph($r('sys.symbol.bolt')).fontSize(20).fontColor([$r('app.color.accent')])
                  Column({ space: 2 }) {
                    Text('极客实时监控（每 2 秒采样）')
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    Text('动态监测电池功率、电流电压、CPU、内存与屏幕实时亮度')
                      .fontSize(11)
                      .fontColor($r('app.color.text_secondary'))
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)

                  Toggle({ type: ToggleType.Switch, isOn: this.liveMonitor })
                    .selectedColor($r('app.color.accent'))
                    .onChange((isOn: boolean) => { this.toggleLiveMonitor(isOn); })
                }
                .width('100%')
              }

              // 2. 电池、实时充放电功率与温控
              LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
                Column({ space: 10 }) {
                  SectionTitleBar({ title: '电池功耗与温控调度', badge: this.info.batteryStatusText, symbol: $r('sys.symbol.battery') })
                  Row({ space: 8 }) {
                    this.statPill('实时功率', this.info.batteryPowerWatts)
                    this.statPill('实时电流', `${this.info.batteryCurrentMa} mA`)
                    this.statPill('电芯电压', `${this.info.batteryVoltageV} V`)
                    this.statPill('电池温度', `${this.info.batteryTempC} ℃`)
                  }
                  .width('100%')

                  this.barItem(
                    `当前电量 · ${this.info.batterySoc}%`,
                    this.info.batteryTypicalMah > 0 ? `典型容量 ${this.info.batteryTypicalMah} mAh` : this.info.batteryTechnology,
                    this.info.batterySoc,
                    this.info.batterySoc <= 15,
                    false,
                    this.info.batterySoc <= 15
                      ? $r('app.color.danger')
                      : (this.info.batterySoc >= 60 ? $r('app.color.success') : $r('app.color.accent'))
                  )

                  this.kvRow('供电接口状态', this.info.batteryPluggedText)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('电池健康度 / 电芯', `${this.info.batteryHealthText} · ${this.info.batteryTechnology}`)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('系统温控等级', this.info.thermalLevelText, this.info.thermalWarm)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('系统电源调度', this.info.powerModeText)
                }
                .width('100%')
              }

              // 3. 处理器、内存与存储负载
              LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
                Column({ space: 10 }) {
                  SectionTitleBar({ title: '处理器、内存与存储', badge: this.info.chipSource, symbol: $r('sys.symbol.bolt') })
                  this.barItem('系统 CPU 实时负载', `整机 ${this.info.cpuUsagePercent}% · 本应用 ${this.info.appCpuUsagePercent}`, this.info.cpuUsagePercent)
                  this.barItem(
                    `运行内存 (${this.info.ramTierGb} GB 物理档位)`,
                    `可用 ${this.info.ramAvailMb} / ${this.info.ramTotalMb} MB (${this.info.ramUsedPercent}%)`,
                    this.info.ramUsedPercent
                  )
                  this.barItem(
                    `内置存储 (${this.info.storageTierLabel})`,
                    `剩余 ${this.info.storageFreeGb} / ${this.info.storageTotalGb} (${this.info.storageUsedPercent}%)`,
                    this.info.storageUsedPercent
                  )

                  this.kvRow('SoC 处理器', `${this.info.chipName} (${this.info.abiList})`, true)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('空闲物理内存 (Free)', `${this.info.ramFreeMb} MB`)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('本进程内存 (PSS / RSS)', `${this.info.appPssMb} / ${this.info.appRssMb}`)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('Native 堆内存', this.info.appNativeHeapMb)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('本应用占用 (包/数据/缓存)', `${this.info.bundleAppMb} / ${this.info.bundleDataMb} / ${this.info.bundleCacheMb}`)
                }
                .width('100%')
              }

              // 4. 屏幕素质与 API 26 实时亮度/HDR 净空
              LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
                Column({ space: 2 }) {
                  SectionTitleBar({ title: '屏幕显示与 HDR 亮度', badge: `${this.info.screenRefreshRateHz} Hz`, symbol: $r('sys.symbol.phone') })
                  this.kvRow('物理分辨率', `${this.info.screenResolution} (${this.info.screenDiagonalInch})`, true)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('可用窗口区域', this.info.screenAvailableRes)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('支持刷新率档位', this.info.screenSupportedRates)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('逻辑密度 / 实测 PPI', `${this.info.screenDpiSpec} · ${this.info.screenExactPpi}`)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('实时屏幕亮度 (API 26)', this.info.screenBrightnessNits, true)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('HDR 动态净空 (API 26)', this.info.screenHdrHeadroom)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('形态与挖孔区域', `${this.info.screenFoldInfo} · ${this.info.screenCutoutInfo}`)
                }
                .width('100%')
              }

              // 5. 系统内核、构建指纹与硬件型号
              LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
                Column({ space: 2 }) {
                  SectionTitleBar({ title: '系统内核与构建指纹', badge: this.info.osReleaseType, symbol: $r('sys.symbol.gearshape') })
                  this.kvRow('系统内核版本 (API 26)', this.info.kernelVersion, true)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('发行版系统', `${this.info.distributionOSName} ${this.info.distributionOSVersion} (${this.info.distributionOSReleaseType})`)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('完整系统名', this.info.osFullName)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('显示版本号', this.info.displayVersion)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('增量版本号', this.info.incrementalVersion)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('SDK / 出厂首发 API', `${this.info.sdkApiLabel} / 首发 API ${this.info.firstApiVersion}`)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('安全补丁级别', this.info.securityPatchTag)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('Bootloader 版本', this.info.bootloaderVersion)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('构建类型与时间', this.info.buildInfo)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('硬件 / 软件代号', `${this.info.hardwareModel} / ${this.info.softwareModel}`)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('厂商 / 型号别名', `${this.info.manufacture} · ${this.info.productModelAlias}`)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('性能分级 / 机身配色', `${this.info.performanceClass} · ${this.info.deviceColor}`)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('系统活跃时长 / 时区', `${this.info.uptimeActive} · ${this.info.timezone}`)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('匿名标识 (ODID)', this.info.odidMasked)
                }
                .width('100%')
              }

              // 6. 网络连接遥测
              LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
                Column({ space: 2 }) {
                  SectionTitleBar({ title: '当前网络链路状态', badge: this.info.netBearerText, symbol: $r('sys.symbol.wifi') })
                  this.kvRow('网络接口 / MTU', `${this.info.netInterfaceName} · ${this.info.netMtu}`)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('协商带宽', this.info.netLinkSpeed)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('本机 IP 地址', this.info.netAddresses)
                  Divider().color($r('app.color.card_border')).opacity(0.6)
                  this.kvRow('DNS 服务器', this.info.netDnsServers)
                }
                .width('100%')
              }

              // 7. 影像模组列表
              if (this.info.cameras.length > 0) {
                LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
                  Column({ space: 8 }) {
                    SectionTitleBar({ title: '影像摄像头模组', badge: `${this.info.cameras.length} 枚`, symbol: $r('sys.symbol.camera') })
                    ForEach(this.info.cameras, (cam: TelemetryCameraItem) => {
                      Row({ space: 8 }) {
                        Text(`${cam.position} · ${cam.cameraType}`)
                          .fontSize(13)
                          .fontWeight(FontWeight.Bold)
                          .fontColor($r('app.color.text_primary'))
                          .layoutWeight(1)
                        Text(`${cam.connection} · ID ${cam.id}`)
                          .fontSize(11)
                          .fontColor($r('app.color.text_secondary'))
                      }
                      .width('100%')
                      .padding({ left: 11, right: 11, top: 8, bottom: 8 })
                      .borderRadius(11)
                      .backgroundColor(AppState.isDark ? '#2B1A263C' : '#94FFFFFF')
                    }, (cam: TelemetryCameraItem) => `cam_${cam.id}`)
                  }
                  .width('100%')
                }
              }

              // 8. 全量板载传感器枚举
              LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
                Column({ space: 8 }) {
                  SectionTitleBar({ title: '板载硬件传感器清单', badge: `共 ${this.info.sensors.length} 颗`, symbol: $r('sys.symbol.compass') })
                  if (this.info.sensors.length === 0) {
                    Text('未读取到板载传感器信息')
                      .fontSize(12.5)
                      .fontColor($r('app.color.text_secondary'))
                  } else {
                    ForEach(
                      this.showAllSensors ? this.info.sensors : this.info.sensors.slice(0, 6),
                      (s: TelemetrySensorItem, idx: number) => {
                        Column({ space: 3 }) {
                          Row() {
                            Text(s.category)
                              .fontSize(13)
                              .fontWeight(FontWeight.Bold)
                              .fontColor($r('app.color.text_primary'))
                              .layoutWeight(1)
                            Text(`${s.powerMa} · 量程 ${s.maxRange}`)
                              .fontSize(10.5)
                              .fontColor($r('app.color.accent'))
                          }
                          .width('100%')
                          Text(`${s.name} · ${s.vendor} (${s.version})`)
                            .fontSize(11)
                            .fontColor($r('app.color.text_secondary'))
                            .width('100%')
                        }
                        .width('100%')
                        .padding({ left: 11, right: 11, top: 8, bottom: 8 })
                        .borderRadius(11)
                        .backgroundColor(AppState.isDark ? '#2B1A263C' : '#94FFFFFF')
                      },
                      (s: TelemetrySensorItem, idx: number) => `sen_${idx}_${s.id}_${s.name}`
                    )

                    if (this.info.sensors.length > 6) {
                      Button(this.showAllSensors ? '收起传感器列表' : `展开全部 ${this.info.sensors.length} 颗传感器`)
                        .width('100%')
                        .height(36)
                        .fontSize(12.5)
                        .fontColor($r('app.color.accent'))
                        .backgroundColor($r('app.color.accent_soft'))
                        .onClick(() => { this.showAllSensors = !this.showAllSensors; })
                    }
                  }
                }
                .width('100%')
              }

              // 底部操作按钮
              Row({ space: 10 }) {
                Button() {
                  Row({ space: 6 }) {
                    SymbolGlyph($r('sys.symbol.arrow_clockwise')).fontSize(16).fontColor([Color.White])
                    Text(this.loading ? '采样中...' : '立即重新采样').fontSize(14).fontWeight(FontWeight.Bold).fontColor(Color.White)
                  }
                }
                .layoutWeight(1)
                .height(46)
                .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
                .borderRadius(15)
                .onClick(() => { this.refresh(); })

                Button() {
                  Row({ space: 6 }) {
                    SymbolGlyph($r('sys.symbol.doc')).fontSize(16).fontColor([$r('app.color.accent')])
                    Text('复制硬件报告').fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.accent'))
                  }
                }
                .layoutWeight(1)
                .height(46)
                .backgroundColor(AppState.isDark ? '#1E3254' : '#D9FFFFFF')
                .border({ width: 0.8, color: AppState.isDark ? '#2B4166' : '#EEFFFFFF' })
                .borderRadius(15)
                .onClick(() => { this.copySummary(); })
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
    })
  }
}
