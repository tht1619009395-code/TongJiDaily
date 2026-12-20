import { batteryInfo, deviceInfo } from '@kit.BasicServicesKit';
import { hidebug } from '@kit.PerformanceAnalysisKit';
import { statfs, storageStatistics } from '@kit.CoreFileKit';
import { display } from '@kit.ArkUI';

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

export interface DeviceTelemetrySnapshot {
  brand: string;
  marketName: string;
  productModel: string;
  osFullName: string;
  sdkApiVersion: number;
  abiList: string;
  chipName: string;
  chipSource: string;
  ramTierGb: number;
  ramTotalMb: number;
  ramAvailMb: number;
  ramUsedPercent: number;
  cpuUsagePercent: number;
  storageTierLabel: string;
  storageTotalGb: string;
  storageFreeGb: string;
  storageUsedPercent: number;
  batterySoc: number;
  batteryTypicalMah: number;
  batteryStatusText: string;
  batteryTempC: string;
  batteryVoltageV: string;
  screenSpec: string;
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
  const tiers = [4, 6, 8, 12, 16, 20, 24];
  for (let i = 0; i < tiers.length; i++) {
    if (gb <= tiers[i] + 0.5) {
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

export async function collectDeviceTelemetry(context: Context): Promise<DeviceTelemetrySnapshot> {
  const brand = deviceInfo.brand || 'HUAWEI';
  const marketName = deviceInfo.marketName || deviceInfo.productModel || 'HarmonyOS 设备';
  const productModel = deviceInfo.productModel || '--';
  const osFullName = deviceInfo.osFullName || `HarmonyOS API ${deviceInfo.sdkApiVersion}`;
  const sdkApi = deviceInfo.sdkApiVersion;
  const abiList = deviceInfo.abiList || 'arm64-v8a';

  // 内存与 CPU
  let ramTotalKb = 0;
  let ramAvailKb = 0;
  let cpuPct = 0;
  try {
    const mem = hidebug.getSystemMemInfo();
    ramTotalKb = Number(mem.totalMem);
    ramAvailKb = Number(mem.availableMem);
  } catch (_e) {
    // ignore
  }
  try {
    cpuPct = Math.round(hidebug.getSystemCpuUsage() * 100);
  } catch (_e) {
    cpuPct = 0;
  }
  const ramTierGb = ramTotalKb > 0 ? snapRamTierGb(ramTotalKb) : 12;
  const ramUsedPct = ramTotalKb > 0 ? Math.min(100, Math.max(0, Math.round(((ramTotalKb - ramAvailKb) / ramTotalKb) * 100))) : 0;

  // 处理器与典型电池容量
  let chipName = '';
  let chipSource = '机型库';
  let batteryMah = 0;
  try {
    if (sdkApi >= 21 && deviceInfo.chipType) {
      chipName = normalizeChipLabel(deviceInfo.chipType);
      if (chipName !== '') {
        chipSource = '系统直读';
      }
    }
  } catch (_e) {
    // ignore
  }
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
    chipName = 'HarmonyOS SoC';
  }

  // 存储
  let totalBytes = 0;
  let freeBytes = 0;
  try {
    totalBytes = await storageStatistics.getTotalSize();
    freeBytes = await storageStatistics.getFreeSize();
  } catch (_e) {
    try {
      totalBytes = statfs.getTotalSizeSync(context.filesDir);
      freeBytes = statfs.getFreeSizeSync(context.filesDir);
    } catch (_e2) {
      // ignore
    }
  }
  const storageUsedPct = totalBytes > 0 ? Math.min(100, Math.max(0, Math.round(((totalBytes - freeBytes) / totalBytes) * 100))) : 0;

  // 电池
  let soc = 0;
  let statusText = '未充电';
  let tempC = '--';
  let voltV = '--';
  try {
    soc = batteryInfo.batterySOC;
    if (batteryInfo.chargingStatus === batteryInfo.BatteryChargeState.ENABLE) {
      statusText = '充电中';
    } else if (batteryInfo.chargingStatus === batteryInfo.BatteryChargeState.FULL) {
      statusText = '已充满';
    }
    tempC = (batteryInfo.batteryTemperature / 10).toFixed(1);
    voltV = (batteryInfo.voltage / 1000000).toFixed(2);
  } catch (_e) {
    // ignore
  }

  // 屏幕
  let screenSpec = '--';
  try {
    const d = display.getDefaultDisplaySync();
    screenSpec = `${d.width}×${d.height} · ${Math.round(d.refreshRate)} Hz · ${Math.round(d.densityDPI)} DPI`;
  } catch (_e) {
    // ignore
  }

  const now = new Date();
  const hh = now.getHours().toString().padStart(2, '0');
  const mm = now.getMinutes().toString().padStart(2, '0');
  const ss = now.getSeconds().toString().padStart(2, '0');

  return {
    brand: brand,
    marketName: marketName,
    productModel: productModel,
    osFullName: osFullName,
    sdkApiVersion: sdkApi,
    abiList: abiList,
    chipName: chipName,
    chipSource: chipSource,
    ramTierGb: ramTierGb,
    ramTotalMb: Math.round(ramTotalKb / 1024),
    ramAvailMb: Math.round(ramAvailKb / 1024),
    ramUsedPercent: ramUsedPct,
    cpuUsagePercent: Math.min(100, Math.max(0, cpuPct)),
    storageTierLabel: totalBytes > 0 ? snapStorageTier(totalBytes) : '--',
    storageTotalGb: totalBytes > 0 ? `${(totalBytes / 1_000_000_000).toFixed(1)} GB` : '--',
    storageFreeGb: freeBytes > 0 ? `${(freeBytes / 1_000_000_000).toFixed(1)} GB` : '--',
    storageUsedPercent: storageUsedPct,
    batterySoc: soc,
    batteryTypicalMah: batteryMah,
    batteryStatusText: statusText,
    batteryTempC: tempC,
    batteryVoltageV: voltV,
    screenSpec: screenSpec,
    refreshedAt: `${hh}:${mm}:${ss}`
  };
}
