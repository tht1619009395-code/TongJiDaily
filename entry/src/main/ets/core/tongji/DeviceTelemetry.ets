import { batteryInfo, deviceInfo, power, systemDateTime, thermal } from '@kit.BasicServicesKit';
import { hidebug } from '@kit.PerformanceAnalysisKit';
import { statfs, storageStatistics } from '@kit.CoreFileKit';
import { display } from '@kit.ArkUI';
import { sensor } from '@kit.SensorServiceKit';
import { camera } from '@kit.CameraKit';
import { connection } from '@kit.NetworkKit';

/**
 * 同济绳网 HarmonyOS API 26+ 数码极客级硬件与系统遥测引擎（100% 自研）
 * 覆盖 SoC/内核/内存/存储/电池实时功率/温控/屏幕亮度HDR/网络/相机模组/全量板载传感器。
 */

export interface HuaweiSpecEntry {
  keyword: string;
  chip: string;
  batteryMah: number;
}

const HUAWEI_SPECS: HuaweiSpecEntry[] = [
  { keyword: 'Mate 80 Pro Max', chip: '麒麟 9030 Pro', batteryMah: 6000 },
  { keyword: 'Mate 80 RS', chip: '麒麟 9030 Pro', batteryMah: 6000 },
  { keyword: 'Mate 80 Pro', chip: '麒麟 9030', batteryMah: 5750 },
  { keyword: 'Mate 80', chip: '麒麟 9020', batteryMah: 5500 },
  { keyword: 'Mate 70 Pro+', chip: '麒麟 9020', batteryMah: 5700 },
  { keyword: 'Mate 70 RS', chip: '麒麟 9020', batteryMah: 5700 },
  { keyword: 'Mate 70 Pro', chip: '麒麟 9020', batteryMah: 5500 },
  { keyword: 'Mate 70', chip: '麒麟 9010', batteryMah: 5300 },
  { keyword: 'Pura 80 Ultra', chip: '麒麟 9020', batteryMah: 5700 },
  { keyword: 'Pura 80 Pro', chip: '麒麟 9020', batteryMah: 5500 },
  { keyword: 'Pura 70 Ultra', chip: '麒麟 9010', batteryMah: 5200 },
  { keyword: 'Pura 70 Pro', chip: '麒麟 9010', batteryMah: 5050 },
  { keyword: 'Mate 60 Pro', chip: '麒麟 9000S', batteryMah: 5000 },
  { keyword: 'Mate X6', chip: '麒麟 9020', batteryMah: 5200 },
  { keyword: 'Mate XT', chip: '麒麟 9010', batteryMah: 5600 },
  { keyword: 'nova 13 Pro', chip: '麒麟 8000', batteryMah: 5000 }
];

export interface TelemetrySensorItem {
  id: number;
  category: string;
  name: string;
  vendor: string;
  maxRange: string;
  powerMa: string;
  version: string;
}

export interface TelemetryCameraItem {
  id: string;
  position: string;
  cameraType: string;
  connection: string;
}

export interface DeviceTelemetrySnapshot {
  // 基础与标识
  brand: string;
  manufacture: string;
  marketName: string;
  productSeries: string;
  productModel: string;
  productModelAlias: string;
  softwareModel: string;
  hardwareModel: string;
  hardwareProfile: string;
  deviceType: string;
  deviceColor: string;
  performanceClass: string;
  bootCount: number;
  odidMasked: string;

  // 系统与内核（API 26+）
  osFullName: string;
  distributionOSName: string;
  distributionOSVersion: string;
  distributionOSApiName: string;
  distributionOSReleaseType: string;
  displayVersion: string;
  incrementalVersion: string;
  osReleaseType: string;
  sdkApiLabel: string;
  sdkApiVersion: number;
  firstApiVersion: number;
  kernelVersion: string;
  securityPatchTag: string;
  bootloaderVersion: string;
  buildInfo: string;
  timezone: string;
  uptimeStartup: string;
  uptimeActive: string;

  // SoC 与性能内存
  chipName: string;
  chipSource: string;
  abiList: string;
  cpuUsagePercent: number;
  appCpuUsagePercent: string;
  ramTierGb: number;
  ramTotalMb: number;
  ramAvailMb: number;
  ramFreeMb: number;
  ramUsedPercent: number;
  appPssMb: string;
  appRssMb: string;
  appNativeHeapMb: string;

  // 存储
  storageTierLabel: string;
  storageTotalGb: string;
  storageUsedGb: string;
  storageFreeGb: string;
  storageUsedPercent: number;
  bundleAppMb: string;
  bundleDataMb: string;
  bundleCacheMb: string;

  // 电池、功率与温控
  batterySoc: number;
  batteryTypicalMah: number;
  batteryStatusText: string;
  batteryPluggedText: string;
  batteryHealthText: string;
  batteryTechnology: string;
  batteryTempC: string;
  batteryVoltageV: string;
  batteryCurrentMa: number;
  batteryPowerWatts: string;
  thermalLevelText: string;
  thermalWarm: boolean;
  powerModeText: string;

  // 屏幕与 HDR 亮度（API 26+）
  screenResolution: string;
  screenAvailableRes: string;
  screenDiagonalInch: string;
  screenRefreshRateHz: number;
  screenSupportedRates: string;
  screenDpiSpec: string;
  screenExactPpi: string;
  screenBrightnessNits: string;
  screenHdrHeadroom: string;
  screenFoldInfo: string;
  screenCutoutInfo: string;

  // 网络
  netBearerText: string;
  netInterfaceName: string;
  netLinkSpeed: string;
  netAddresses: string;
  netDnsServers: string;
  netMtu: string;

  // 影像与传感器
  cameras: TelemetryCameraItem[];
  sensors: TelemetrySensorItem[];

  refreshedAt: string;
}

export function normalizeChipLabel(raw: string): string {
  const s = (raw || '').trim();
  if (s === '') {
    return '';
  }
  return s.replace(/^Kirin\s*/i, '麒麟 ');
}

export function snapRamTierGb(totalKb: number): number {
  const gb = totalKb / (1024 * 1024);
  const tiers = [4, 6, 8, 12, 16, 20, 24, 32];
  for (let i = 0; i < tiers.length; i++) {
    if (gb <= tiers[i] + 0.6) {
      return tiers[i];
    }
  }
  return Math.ceil(gb);
}

export function snapStorageTier(totalBytes: number): string {
  const gb = totalBytes / 1_000_000_000;
  if (gb <= 140) {
    return '128 GB';
  }
  if (gb <= 280) {
    return '256 GB';
  }
  if (gb <= 560) {
    return '512 GB';
  }
  if (gb <= 1150) {
    return '1 TB';
  }
  return '2 TB';
}

export function formatDurationMs(ms: number): string {
  if (ms <= 0 || Number.isNaN(ms)) {
    return '--';
  }
  const totalSec = Math.floor(ms / 1000);
  const days = Math.floor(totalSec / 86400);
  const hours = Math.floor((totalSec % 86400) / 3600);
  const mins = Math.floor((totalSec % 3600) / 60);
  if (days > 0) {
    return `${days}天 ${hours}时 ${mins}分`;
  }
  if (hours > 0) {
    return `${hours}小时 ${mins}分`;
  }
  return `${mins} 分钟`;
}

function mapSensorCategory(id: number): string {
  const map: Record<number, string> = {
    1: '加速度计',
    2: '陀螺仪',
    5: '环境光',
    6: '磁力计',
    8: '气压计',
    10: '霍尔磁控',
    12: '距离接近',
    13: '湿度',
    256: '方向姿态',
    257: '重力感应',
    258: '线性加速度',
    259: '旋转矢量',
    260: '环境温度',
    261: '未校准磁场',
    263: '游戏旋转矢量',
    264: '未校准陀螺仪',
    265: '显著运动',
    266: '计步检测',
    267: '计步器',
    268: '地磁旋转矢量',
    278: '心率监测',
    280: '佩戴检测'
  };
  return map[id] ?? `传感器 #${id}`;
}

function mapThermalLevel(level: thermal.ThermalLevel): string {
  switch (level) {
    case thermal.ThermalLevel.COOL:
      return '凉爽 (Cool)';
    case thermal.ThermalLevel.NORMAL:
      return '正常 (Normal)';
    case thermal.ThermalLevel.WARM:
      return '微温 (Warm)';
    case thermal.ThermalLevel.HOT:
      return '温热 (Hot)';
    case thermal.ThermalLevel.OVERHEATED:
      return '偏热 (Overheated)';
    case thermal.ThermalLevel.WARNING:
      return '过热预警 (Warning)';
    case thermal.ThermalLevel.EMERGENCY:
      return '紧急温控 (Emergency)';
    default:
      return `级别 ${level}`;
  }
}

function mapPowerMode(mode: power.DevicePowerMode): string {
  switch (mode) {
    case power.DevicePowerMode.MODE_NORMAL:
      return '标准平衡模式';
    case power.DevicePowerMode.MODE_POWER_SAVE:
      return '低电量省电模式';
    case power.DevicePowerMode.MODE_PERFORMANCE:
      return '高性能模式';
    case power.DevicePowerMode.MODE_EXTREME_POWER_SAVE:
      return '超级省电模式';
    default:
      return `模式 ${mode}`;
  }
}

function mapPluggedType(plugged: batteryInfo.BatteryPluggedType): string {
  switch (plugged) {
    case batteryInfo.BatteryPluggedType.AC:
      return 'AC 电源适配器';
    case batteryInfo.BatteryPluggedType.USB:
      return 'USB 供电';
    case batteryInfo.BatteryPluggedType.WIRELESS:
      return '无线充电';
    case batteryInfo.BatteryPluggedType.NONE:
      return '电池供电 (未插电)';
    default:
      return '未知来源';
  }
}

function mapBatteryHealth(health: batteryInfo.BatteryHealthState): string {
  switch (health) {
    case batteryInfo.BatteryHealthState.GOOD:
      return '良好 (Good)';
    case batteryInfo.BatteryHealthState.OVERHEAT:
      return '温度偏高 (Overheat)';
    case batteryInfo.BatteryHealthState.OVERVOLTAGE:
      return '电压过高 (Overvoltage)';
    case batteryInfo.BatteryHealthState.COLD:
      return '低温状态 (Cold)';
    case batteryInfo.BatteryHealthState.DEAD:
      return '已损耗 (Dead)';
    default:
      return '正常';
  }
}

function mapCameraPosition(pos: camera.CameraPosition): string {
  switch (pos) {
    case camera.CameraPosition.CAMERA_POSITION_BACK:
      return '后置';
    case camera.CameraPosition.CAMERA_POSITION_FRONT:
      return '前置';
    case camera.CameraPosition.CAMERA_POSITION_FOLD_INNER:
      return '内屏折叠';
    default:
      return '未指定';
  }
}

function mapCameraType(tp: camera.CameraType): string {
  switch (tp) {
    case camera.CameraType.CAMERA_TYPE_WIDE_ANGLE:
      return '广角主摄';
    case camera.CameraType.CAMERA_TYPE_ULTRA_WIDE:
      return '超广角';
    case camera.CameraType.CAMERA_TYPE_TELEPHOTO:
      return '长焦镜头';
    case camera.CameraType.CAMERA_TYPE_TRUE_DEPTH:
      return '深感 / 3D 人脸';
    default:
      return '标准镜头';
  }
}

function mapBearerType(b: connection.NetBearType): string {
  switch (b) {
    case connection.NetBearType.BEARER_WIFI:
      return 'Wi-Fi';
    case connection.NetBearType.BEARER_CELLULAR:
      return '蜂窝移动网络';
    case connection.NetBearType.BEARER_ETHERNET:
      return '有线以太网';
    case connection.NetBearType.BEARER_VPN:
      return 'VPN 隧道';
    default:
      return '其他网络';
  }
}

export async function collectDeviceTelemetry(context: Context): Promise<DeviceTelemetrySnapshot> {
  // 1. 设备标识与 API 26 专属信息
  const brand = deviceInfo.brand || 'HUAWEI';
  const manufacture = deviceInfo.manufacture || brand;
  const marketName = deviceInfo.marketName || deviceInfo.productModel || 'HarmonyOS 设备';
  const productSeries = deviceInfo.productSeries || '--';
  const productModel = deviceInfo.productModel || '--';
  const productModelAlias = deviceInfo.productModelAlias || '--';
  const softwareModel = deviceInfo.softwareModel || '--';
  const hardwareModel = deviceInfo.hardwareModel || '--';
  const hardwareProfile = deviceInfo.hardwareProfile || '--';
  const deviceType = deviceInfo.deviceType || 'phone';

  let deviceColor = '--';
  let bootCount = 0;
  let kernelVersion = '--';
  let performanceClass = '--';
  let odidMasked = '--';
  try {
    deviceColor = deviceInfo.deviceColor || '--';
  } catch (_e) { /* ignore */ }
  try {
    bootCount = deviceInfo.bootCount || 0;
  } catch (_e) { /* ignore */ }
  try {
    kernelVersion = deviceInfo.kernelVersion || '--';
  } catch (_e) { /* ignore */ }
  try {
    performanceClass = `Level ${deviceInfo.performanceClass}`;
  } catch (_e) { /* ignore */ }
  try {
    const rawOdid = deviceInfo.ODID || '';
    if (rawOdid.length > 10) {
      odidMasked = `${rawOdid.slice(0, 6)}····${rawOdid.slice(-4)}`;
    } else if (rawOdid !== '') {
      odidMasked = rawOdid;
    }
  } catch (_e) { /* ignore */ }

  const osFullName = deviceInfo.osFullName || `HarmonyOS API ${deviceInfo.sdkApiVersion}`;
  const distributionOSName = deviceInfo.distributionOSName || 'HarmonyOS';
  const distributionOSVersion = deviceInfo.distributionOSVersion || '--';
  const distributionOSApiName = deviceInfo.distributionOSApiName || `API ${deviceInfo.sdkApiVersion}`;
  const distributionOSReleaseType = deviceInfo.distributionOSReleaseType || deviceInfo.osReleaseType || 'Release';
  const displayVersion = deviceInfo.displayVersion || '--';
  const incrementalVersion = deviceInfo.incrementalVersion || '--';
  const osReleaseType = deviceInfo.osReleaseType || 'Release';
  const sdkApi = deviceInfo.sdkApiVersion;
  let sdkApiLabel = `API ${sdkApi}`;
  try {
    sdkApiLabel = `API ${sdkApi}.${deviceInfo.sdkMinorApiVersion}.${deviceInfo.sdkPatchApiVersion}`;
  } catch (_e) { /* ignore */ }
  const firstApiVersion = deviceInfo.firstApiVersion || 0;
  const securityPatchTag = deviceInfo.securityPatchTag || '--';
  const bootloaderVersion = deviceInfo.bootloaderVersion || '--';
  const abiList = deviceInfo.abiList || 'arm64-v8a';
  const buildInfo = `${deviceInfo.buildType || 'user'} · ${deviceInfo.buildTime || '--'}`;

  // 运行时长与时区
  let timezone = '--';
  let uptimeStartup = '--';
  let uptimeActive = '--';
  try {
    timezone = systemDateTime.getTimezoneSync();
    uptimeStartup = formatDurationMs(systemDateTime.getUptime(systemDateTime.TimeType.STARTUP, false));
    uptimeActive = formatDurationMs(systemDateTime.getUptime(systemDateTime.TimeType.ACTIVE, false));
  } catch (_e) { /* ignore */ }

  // 2. CPU 与内存遥测
  let ramTotalKb = 0;
  let ramAvailKb = 0;
  let ramFreeKb = 0;
  let cpuPct = 0;
  let appCpuStr = '--';
  let appPssMb = '--';
  let appRssMb = '--';
  let appNativeHeapMb = '--';
  try {
    const mem = hidebug.getSystemMemInfo();
    ramTotalKb = Number(mem.totalMem);
    ramAvailKb = Number(mem.availableMem);
    ramFreeKb = Number(mem.freeMem);
  } catch (_e) { /* ignore */ }
  try {
    cpuPct = Math.min(100, Math.max(0, Math.round(hidebug.getSystemCpuUsage() * 100)));
  } catch (_e) { /* ignore */ }
  try {
    appCpuStr = `${(hidebug.getCpuUsage() * 100).toFixed(1)}%`;
  } catch (_e) { /* ignore */ }
  try {
    const nativeMem = hidebug.getAppNativeMemInfo();
    appPssMb = `${(Number(nativeMem.pss) / 1024).toFixed(1)} MB`;
    appRssMb = `${(Number(nativeMem.rss) / 1024).toFixed(1)} MB`;
    appNativeHeapMb = `${(Number(hidebug.getNativeHeapAllocatedSize()) / (1024 * 1024)).toFixed(1)} / ${(Number(hidebug.getNativeHeapSize()) / (1024 * 1024)).toFixed(1)} MB`;
  } catch (_e) { /* ignore */ }

  const ramTierGb = ramTotalKb > 0 ? snapRamTierGb(ramTotalKb) : 12;
  const ramUsedPct = ramTotalKb > 0 ? Math.min(100, Math.max(0, Math.round(((ramTotalKb - ramAvailKb) / ramTotalKb) * 100))) : 0;

  // 3. 处理器芯片直读（API 21+ / 26）+ 机型典型参数补全
  let chipName = '';
  let chipSource = '机型规格库';
  let batteryMah = 0;
  try {
    if (deviceInfo.chipType) {
      chipName = normalizeChipLabel(deviceInfo.chipType);
      if (chipName !== '') {
        chipSource = '系统底层直读';
      }
    }
  } catch (_e) { /* ignore */ }
  for (let i = 0; i < HUAWEI_SPECS.length; i++) {
    const spec = HUAWEI_SPECS[i];
    if (marketName.includes(spec.keyword) || productModel.includes(spec.keyword)) {
      if (chipName === '') {
        chipName = (spec.keyword === 'Mate 80 Pro' && ramTierGb >= 16) ? '麒麟 9030 Pro' : spec.chip;
      }
      batteryMah = spec.batteryMah;
      break;
    }
  }
  if (chipName === '') {
    chipName = hardwareModel !== '--' ? hardwareModel : 'HarmonyOS SoC';
  }

  // 4. 存储空间与应用体积
  let totalBytes = 0;
  let freeBytes = 0;
  let bundleAppMb = '--';
  let bundleDataMb = '--';
  let bundleCacheMb = '--';
  try {
    totalBytes = await storageStatistics.getTotalSize();
    freeBytes = await storageStatistics.getFreeSize();
  } catch (_e) {
    try {
      totalBytes = statfs.getTotalSizeSync(context.filesDir);
      freeBytes = statfs.getFreeSizeSync(context.filesDir);
    } catch (_e2) { /* ignore */ }
  }
  try {
    const bStats = await storageStatistics.getCurrentBundleStats();
    bundleAppMb = `${(bStats.appSize / (1024 * 1024)).toFixed(1)} MB`;
    bundleDataMb = `${(bStats.dataSize / (1024 * 1024)).toFixed(1)} MB`;
    bundleCacheMb = `${(bStats.cacheSize / (1024 * 1024)).toFixed(1)} MB`;
  } catch (_e) { /* ignore */ }
  const usedBytes = Math.max(0, totalBytes - freeBytes);
  const storageUsedPct = totalBytes > 0 ? Math.min(100, Math.max(0, Math.round((usedBytes / totalBytes) * 100))) : 0;

  // 5. 电池、实时功率与温控
  let soc = 0;
  let statusText = '未充电';
  let pluggedText = '电池供电';
  let healthText = '良好';
  let technology = '--';
  let tempC = '--';
  let voltV = '--';
  let currentMa = 0;
  let powerWatts = '--';
  try {
    soc = batteryInfo.batterySOC;
    if (batteryInfo.chargingStatus === batteryInfo.BatteryChargeState.ENABLE) {
      statusText = '充电中';
    } else if (batteryInfo.chargingStatus === batteryInfo.BatteryChargeState.FULL) {
      statusText = '已充满';
    } else if (batteryInfo.chargingStatus === batteryInfo.BatteryChargeState.DISABLE) {
      statusText = '未充电';
    }
    pluggedText = mapPluggedType(batteryInfo.pluggedType);
    healthText = mapBatteryHealth(batteryInfo.healthStatus);
    technology = batteryInfo.technology || 'Li-ion / Si-C';
    tempC = (batteryInfo.batteryTemperature / 10).toFixed(1);
    const vNum = batteryInfo.voltage / 1_000_000;
    voltV = vNum.toFixed(3);
    currentMa = batteryInfo.nowCurrent;
    const w = Math.abs(vNum * (currentMa / 1000));
    powerWatts = `${currentMa > 0 ? '+' : (currentMa < 0 ? '-' : '')}${w.toFixed(2)} W`;
  } catch (_e) { /* ignore */ }

  let thermalLevelText = '--';
  let thermalWarm = false;
  let powerModeText = '--';
  try {
    const lv = thermal.getLevel();
    thermalLevelText = mapThermalLevel(lv);
    thermalWarm = lv >= thermal.ThermalLevel.HOT;
  } catch (_e) { /* ignore */ }
  try {
    powerModeText = mapPowerMode(power.getPowerMode());
  } catch (_e) { /* ignore */ }

  // 6. 屏幕与 API 26 实时亮度 / HDR 净空
  let screenResolution = '--';
  let screenAvailableRes = '--';
  let screenDiagonalInch = '--';
  let screenRefreshRateHz = 60;
  let screenSupportedRates = '--';
  let screenDpiSpec = '--';
  let screenExactPpi = '--';
  let screenBrightnessNits = '--';
  let screenHdrHeadroom = '--';
  let screenFoldInfo = '直板形态';
  let screenCutoutInfo = '--';
  try {
    const d = display.getDefaultDisplaySync();
    screenResolution = `${d.width} × ${d.height} px`;
    screenAvailableRes = `${d.availableWidth} × ${d.availableHeight} px`;
    screenRefreshRateHz = Math.round(d.refreshRate);
    screenDpiSpec = `${Math.round(d.densityDPI)} DPI · ${d.densityPixels.toFixed(2)}x`;
    if (d.xDPI > 0 && d.yDPI > 0) {
      const wIn = d.width / d.xDPI;
      const hIn = d.height / d.yDPI;
      const diag = Math.sqrt(wIn * wIn + hIn * hIn);
      screenDiagonalInch = `约 ${diag.toFixed(2)} 英寸`;
      screenExactPpi = `${Math.round(d.xDPI)} × ${Math.round(d.yDPI)} PPI`;
    }
    if (d.supportedRefreshRates && d.supportedRefreshRates.length > 0) {
      const uniqRates: number[] = [];
      for (let i = 0; i < d.supportedRefreshRates.length; i++) {
        const r = Math.round(d.supportedRefreshRates[i]);
        if (!uniqRates.includes(r)) {
          uniqRates.push(r);
        }
      }
      uniqRates.sort((a, b) => a - b);
      screenSupportedRates = uniqRates.map((r: number) => `${r}`).join(' / ') + ' Hz';
    } else {
      screenSupportedRates = `${screenRefreshRateHz} Hz`;
    }
    try {
      const bInfo = display.getBrightnessInfo(d.id);
      screenBrightnessNits = `${bInfo.sdrNits.toFixed(0)} nits (SDR)`;
      screenHdrHeadroom = `当前 ${bInfo.currentHeadroom.toFixed(2)}x · 峰值 ${bInfo.maxHeadroom.toFixed(2)}x`;
    } catch (_eb) { /* ignore */ }
    try {
      if (display.isFoldable()) {
        screenFoldInfo = `折叠屏 (状态 ${display.getFoldStatus()})`;
      }
    } catch (_ef) { /* ignore */ }
    try {
      const cutout = await d.getCutoutInfo();
      const count = cutout.boundingRects ? cutout.boundingRects.length : 0;
      if (count > 0) {
        const r0 = cutout.boundingRects[0];
        screenCutoutInfo = `${count} 处挖孔 (${r0.width}×${r0.height} px)`;
      } else {
        screenCutoutInfo = '无物理挖孔';
      }
    } catch (_ec) { /* ignore */ }
  } catch (_e) { /* ignore */ }

  // 7. 网络连接详情
  let netBearerText = '未连接';
  let netInterfaceName = '--';
  let netLinkSpeed = '--';
  let netAddresses = '--';
  let netDnsServers = '--';
  let netMtu = '--';
  try {
    const net = connection.getDefaultNetSync();
    if (net && net.netId > 0) {
      const cap = connection.getNetCapabilitiesSync(net);
      if (cap.bearerTypes && cap.bearerTypes.length > 0) {
        netBearerText = cap.bearerTypes.map((b: connection.NetBearType) => mapBearerType(b)).join(' + ');
      }
      const downMbps = cap.linkDownBandwidthKbps ? (cap.linkDownBandwidthKbps / 1000).toFixed(0) : '0';
      const upMbps = cap.linkUpBandwidthKbps ? (cap.linkUpBandwidthKbps / 1000).toFixed(0) : '0';
      if (downMbps !== '0' || upMbps !== '0') {
        netLinkSpeed = `下行 ${downMbps} Mbps / 上行 ${upMbps} Mbps`;
      }
      const props = connection.getConnectionPropertiesSync(net);
      netInterfaceName = props.interfaceName || '--';
      if (props.mtu > 0) {
        netMtu = `${props.mtu} bytes`;
      }
      if (props.linkAddresses && props.linkAddresses.length > 0) {
        const ips: string[] = [];
        for (let i = 0; i < Math.min(props.linkAddresses.length, 3); i++) {
          ips.push(props.linkAddresses[i].address.address);
        }
        netAddresses = ips.join(' / ');
      }
      if (props.dnses && props.dnses.length > 0) {
        const dns: string[] = [];
        for (let i = 0; i < Math.min(props.dnses.length, 2); i++) {
          dns.push(props.dnses[i].address);
        }
        netDnsServers = dns.join(', ');
      }
    }
  } catch (_e) { /* ignore */ }

  // 8. 摄像头模组枚举
  const cameras: TelemetryCameraItem[] = [];
  try {
    const camMgr = camera.getCameraManager(context);
    const list = camMgr.getSupportedCameras();
    for (let i = 0; i < list.length; i++) {
      const c = list[i];
      cameras.push({
        id: c.cameraId,
        position: mapCameraPosition(c.cameraPosition),
        cameraType: mapCameraType(c.cameraType),
        connection: c.connectionType === camera.ConnectionType.CAMERA_CONNECTION_BUILT_IN ? '内置模组' : '外接/协同'
      });
    }
  } catch (_e) { /* ignore */ }

  // 9. 板载硬件传感器全量枚举
  const sensors: TelemetrySensorItem[] = [];
  try {
    const sList = sensor.getSensorListSync();
    for (let i = 0; i < sList.length; i++) {
      const s = sList[i];
      sensors.push({
        id: s.sensorId,
        category: mapSensorCategory(s.sensorId),
        name: s.sensorName || '--',
        vendor: s.vendorName || '--',
        maxRange: `${Number(s.maxRange.toFixed(2))}`,
        powerMa: `${Number(s.power.toFixed(2))} mA`,
        version: `HW ${s.hardwareVersion} / FW ${s.firmwareVersion}`
      });
    }
  } catch (_e) { /* ignore */ }

  const now = new Date();
  const hh = now.getHours().toString().padStart(2, '0');
  const mm = now.getMinutes().toString().padStart(2, '0');
  const ss = now.getSeconds().toString().padStart(2, '0');

  return {
    brand: brand,
    manufacture: manufacture,
    marketName: marketName,
    productSeries: productSeries,
    productModel: productModel,
    productModelAlias: productModelAlias,
    softwareModel: softwareModel,
    hardwareModel: hardwareModel,
    hardwareProfile: hardwareProfile,
    deviceType: deviceType,
    deviceColor: deviceColor,
    performanceClass: performanceClass,
    bootCount: bootCount,
    odidMasked: odidMasked,

    osFullName: osFullName,
    distributionOSName: distributionOSName,
    distributionOSVersion: distributionOSVersion,
    distributionOSApiName: distributionOSApiName,
    distributionOSReleaseType: distributionOSReleaseType,
    displayVersion: displayVersion,
    incrementalVersion: incrementalVersion,
    osReleaseType: osReleaseType,
    sdkApiLabel: sdkApiLabel,
    sdkApiVersion: sdkApi,
    firstApiVersion: firstApiVersion,
    kernelVersion: kernelVersion,
    securityPatchTag: securityPatchTag,
    bootloaderVersion: bootloaderVersion,
    buildInfo: buildInfo,
    timezone: timezone,
    uptimeStartup: uptimeStartup,
    uptimeActive: uptimeActive,

    chipName: chipName,
    chipSource: chipSource,
    abiList: abiList,
    cpuUsagePercent: cpuPct,
    appCpuUsagePercent: appCpuStr,
    ramTierGb: ramTierGb,
    ramTotalMb: Math.round(ramTotalKb / 1024),
    ramAvailMb: Math.round(ramAvailKb / 1024),
    ramFreeMb: Math.round(ramFreeKb / 1024),
    ramUsedPercent: ramUsedPct,
    appPssMb: appPssMb,
    appRssMb: appRssMb,
    appNativeHeapMb: appNativeHeapMb,

    storageTierLabel: totalBytes > 0 ? snapStorageTier(totalBytes) : '--',
    storageTotalGb: totalBytes > 0 ? `${(totalBytes / 1_000_000_000).toFixed(2)} GB` : '--',
    storageUsedGb: totalBytes > 0 ? `${(usedBytes / 1_000_000_000).toFixed(2)} GB` : '--',
    storageFreeGb: freeBytes > 0 ? `${(freeBytes / 1_000_000_000).toFixed(2)} GB` : '--',
    storageUsedPercent: storageUsedPct,
    bundleAppMb: bundleAppMb,
    bundleDataMb: bundleDataMb,
    bundleCacheMb: bundleCacheMb,

    batterySoc: soc,
    batteryTypicalMah: batteryMah,
    batteryStatusText: statusText,
    batteryPluggedText: pluggedText,
    batteryHealthText: healthText,
    batteryTechnology: technology,
    batteryTempC: tempC,
    batteryVoltageV: voltV,
    batteryCurrentMa: currentMa,
    batteryPowerWatts: powerWatts,
    thermalLevelText: thermalLevelText,
    thermalWarm: thermalWarm,
    powerModeText: powerModeText,

    screenResolution: screenResolution,
    screenAvailableRes: screenAvailableRes,
    screenDiagonalInch: screenDiagonalInch,
    screenRefreshRateHz: screenRefreshRateHz,
    screenSupportedRates: screenSupportedRates,
    screenDpiSpec: screenDpiSpec,
    screenExactPpi: screenExactPpi,
    screenBrightnessNits: screenBrightnessNits,
    screenHdrHeadroom: screenHdrHeadroom,
    screenFoldInfo: screenFoldInfo,
    screenCutoutInfo: screenCutoutInfo,

    netBearerText: netBearerText,
    netInterfaceName: netInterfaceName,
    netLinkSpeed: netLinkSpeed,
    netAddresses: netAddresses,
    netDnsServers: netDnsServers,
    netMtu: netMtu,

    cameras: cameras,
    sensors: sensors,
    refreshedAt: `${hh}:${mm}:${ss}`
  };
}

export function formatEnthusiastReport(s: DeviceTelemetrySnapshot): string {
  const headline = s.marketName.toLowerCase().startsWith(s.brand.toLowerCase())
    ? s.marketName
    : `${s.brand} ${s.marketName}`;
  const lines: string[] = [
    `【${headline} (${s.productModel}) 硬件与系统详单】`,
    `• 处理器 SoC：${s.chipName} (${s.chipSource}) | ABI: ${s.abiList}`,
    `• 操作系统：${s.distributionOSName} ${s.distributionOSVersion} (${s.displayVersion})`,
    `• 系统内核：${s.kernelVersion}`,
    `• API 与补丁：${s.sdkApiLabel} (首发 API ${s.firstApiVersion}) | 安全补丁 ${s.securityPatchTag}`,
    `• 设备外观与开机：机身配色 ${s.deviceColor} | 累计开机 ${s.bootCount} 次 | 本次运行 ${s.uptimeStartup}`,
    `• 运行内存：${s.ramTierGb} GB (系统识别 ${s.ramTotalMb} MB，可用 ${s.ramAvailMb} MB，占用 ${s.ramUsedPercent}%)`,
    `• 机身存储：${s.storageTierLabel} (总计 ${s.storageTotalGb}，剩余 ${s.storageFreeGb}，占用 ${s.storageUsedPercent}%)`,
    `• 电池与功耗：${s.batterySoc}% (${s.batteryStatusText} / ${s.batteryPluggedText}) | ${s.batteryVoltageV} V / ${s.batteryCurrentMa} mA (${s.batteryPowerWatts}) | ${s.batteryTempC} ℃ | ${s.batteryHealthText}`,
    `• 温控与调度：${s.thermalLevelText} | ${s.powerModeText}`,
    `• 屏幕显示：${s.screenResolution} (${s.screenDiagonalInch}) | 刷新率 ${s.screenRefreshRateHz} Hz (支持 ${s.screenSupportedRates}) | ${s.screenDpiSpec} (${s.screenExactPpi})`,
    `• 亮度与 HDR：${s.screenBrightnessNits} | ${s.screenHdrHeadroom} | ${s.screenCutoutInfo}`,
    `• 网络状态：${s.netBearerText} (${s.netInterfaceName}) | ${s.netLinkSpeed} | IP: ${s.netAddresses}`,
    `• 影像模组：共检测到 ${s.cameras.length} 个摄像头模组`,
    `• 板载传感器：共检测到 ${s.sensors.length} 颗硬件传感器`
  ];
  return lines.join('\n');
}
