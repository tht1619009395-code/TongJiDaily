/**
 * HarmonyOS NEXT 设备硬件识别与规格映射工具（纯函数模块，支持单元测试）
 *
 * 结合系统实时接口（deviceInfo.chipType / marketName / productModel、hidebug.getSystemMemInfo、
 * storageStatistics / statfs、batteryInfo）与华为鸿蒙机型硬件规格库，
 * 实现处理器型号、标称电池容量、运行内存与机身存储分档的精准识别。
 */

export interface DeviceHardwareSpec {
  chipName: string;
  chipDetail: string;
  chipSource: 'system' | 'matched' | 'fallback';
  batteryTypicalMah: number;
  chargingSpec: string;
  seriesTag: string;
}

interface HuaweiModelEntry {
  modelPrefixes: string[];
  nameKeywords: string[];
  chipName: string;
  chipNameHighRam?: string; // 如 Mate 80 Pro：12GB 为麒麟 9030，16GB 为麒麟 9030 Pro
  highRamThresholdGb?: number;
  chipDetail: string;
  batteryTypicalMah: number;
  chargingSpec: string;
  seriesTag: string;
}

const HUAWEI_MODEL_DB: HuaweiModelEntry[] = [
  // === Mate 80 系列 ===
  {
    modelPrefixes: ['SGT-AL50'],
    nameKeywords: ['mate 80 rs', 'mate80 rs'],
    chipName: '麒麟 9030 Pro',
    chipDetail: '华为自研旗舰 SoC · 马良 GPU · 达芬奇 NPU',
    batteryTypicalMah: 6000,
    chargingSpec: '100W 有线 · 80W 无线',
    seriesTag: 'Mate 80 系列'
  },
  {
    modelPrefixes: ['SGT-AL10', 'SGT-AL00', 'SGT-'],
    nameKeywords: ['mate 80 pro max', 'mate80 pro max'],
    chipName: '麒麟 9030 Pro',
    chipDetail: '华为自研旗舰 SoC · 马良 GPU · 达芬奇 NPU',
    batteryTypicalMah: 6000,
    chargingSpec: '100W 有线 · 80W 无线',
    seriesTag: 'Mate 80 系列'
  },
  {
    modelPrefixes: [],
    nameKeywords: ['mate 80 pro', 'mate80 pro'],
    chipName: '麒麟 9030',
    chipNameHighRam: '麒麟 9030 Pro',
    highRamThresholdGb: 15,
    chipDetail: '华为自研旗舰 SoC · 马良 GPU · 达芬奇 NPU',
    batteryTypicalMah: 5750,
    chargingSpec: '100W 有线 · 80W 无线',
    seriesTag: 'Mate 80 系列'
  },
  {
    modelPrefixes: [],
    nameKeywords: ['mate 80', 'mate80'],
    chipName: '麒麟 9020',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 920 GPU',
    batteryTypicalMah: 5750,
    chargingSpec: '66W 有线 · 50W 无线',
    seriesTag: 'Mate 80 系列'
  },

  // === Pura 80 系列 ===
  {
    modelPrefixes: [],
    nameKeywords: ['pura 80 ultra', 'pura80 ultra'],
    chipName: '麒麟 9020',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 920 GPU',
    batteryTypicalMah: 5700,
    chargingSpec: '100W 有线 · 80W 无线',
    seriesTag: 'Pura 80 系列'
  },
  {
    modelPrefixes: ['LMR-AL10', 'LMR-AL00', 'LMR-'],
    nameKeywords: ['pura 80 pro+', 'pura 80 pro', 'pura80 pro'],
    chipName: '麒麟 9020',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 920 GPU',
    batteryTypicalMah: 5700,
    chargingSpec: '100W 有线 · 80W 无线',
    seriesTag: 'Pura 80 系列'
  },
  {
    modelPrefixes: [],
    nameKeywords: ['pura 80', 'pura80'],
    chipName: '麒麟 9010S',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 5600,
    chargingSpec: '66W 有线 · 50W 无线',
    seriesTag: 'Pura 80 系列'
  },

  // === Pura X 阔折叠系列 ===
  {
    modelPrefixes: [],
    nameKeywords: ['pura x max'],
    chipName: '麒麟 9030 Pro',
    chipDetail: '华为自研旗舰 SoC · 马良 GPU',
    batteryTypicalMah: 5300,
    chargingSpec: '66W 有线 · 40W 无线',
    seriesTag: 'Pura X 系列'
  },
  {
    modelPrefixes: ['VDE-'],
    nameKeywords: ['pura x'],
    chipName: '麒麟 9020',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 920 GPU',
    batteryTypicalMah: 4720,
    chargingSpec: '66W 有线 · 40W 无线',
    seriesTag: 'Pura X 系列'
  },

  // === Mate 70 系列 ===
  {
    modelPrefixes: ['VLN-'],
    nameKeywords: ['mate 70 rs', 'mate70 rs'],
    chipName: '麒麟 9020',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 920 GPU',
    batteryTypicalMah: 5700,
    chargingSpec: '100W 有线 · 80W 无线',
    seriesTag: 'Mate 70 系列'
  },
  {
    modelPrefixes: ['PLA-'],
    nameKeywords: ['mate 70 pro+', 'mate70 pro+'],
    chipName: '麒麟 9020',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 920 GPU',
    batteryTypicalMah: 5700,
    chargingSpec: '100W 有线 · 80W 无线',
    seriesTag: 'Mate 70 系列'
  },
  {
    modelPrefixes: ['PLR-AL50'],
    nameKeywords: ['mate 70 pro 优享版'],
    chipName: '麒麟 9020A',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 920 GPU',
    batteryTypicalMah: 5500,
    chargingSpec: '100W 有线 · 80W 无线',
    seriesTag: 'Mate 70 系列'
  },
  {
    modelPrefixes: ['PLR-'],
    nameKeywords: ['mate 70 pro', 'mate70 pro'],
    chipName: '麒麟 9020',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 920 GPU',
    batteryTypicalMah: 5500,
    chargingSpec: '100W 有线 · 80W 无线',
    seriesTag: 'Mate 70 系列'
  },
  {
    modelPrefixes: ['CFS-', 'CLS-'],
    nameKeywords: ['mate 70', 'mate70'],
    chipName: '麒麟 9010',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 5300,
    chargingSpec: '66W 有线 · 50W 无线',
    seriesTag: 'Mate 70 系列'
  },

  // === Pura 70 系列 ===
  {
    modelPrefixes: ['HBP-'],
    nameKeywords: ['pura 70 ultra', 'pura70 ultra'],
    chipName: '麒麟 9010',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 5200,
    chargingSpec: '100W 有线 · 80W 无线',
    seriesTag: 'Pura 70 系列'
  },
  {
    modelPrefixes: ['HBN-'],
    nameKeywords: ['pura 70 pro+', 'pura 70 pro', 'pura70 pro'],
    chipName: '麒麟 9010',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 5050,
    chargingSpec: '100W 有线 · 80W 无线',
    seriesTag: 'Pura 70 系列'
  },
  {
    modelPrefixes: ['ADY-'],
    nameKeywords: ['pura 70 北斗', 'pura 70', 'pura70'],
    chipName: '麒麟 9000S1',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 4900,
    chargingSpec: '66W 有线 · 50W 无线',
    seriesTag: 'Pura 70 系列'
  },

  // === Mate 60 系列 ===
  {
    modelPrefixes: ['ALN-AL10'],
    nameKeywords: ['mate 60 rs', 'mate 60 pro+'],
    chipName: '麒麟 9000S',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 5000,
    chargingSpec: '88W 有线 · 50W 无线',
    seriesTag: 'Mate 60 系列'
  },
  {
    modelPrefixes: ['ALN-'],
    nameKeywords: ['mate 60 pro', 'mate60 pro'],
    chipName: '麒麟 9000S',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 5000,
    chargingSpec: '88W 有线 · 50W 无线',
    seriesTag: 'Mate 60 系列'
  },
  {
    modelPrefixes: ['BRA-'],
    nameKeywords: ['mate 60', 'mate60'],
    chipName: '麒麟 9000S',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 4750,
    chargingSpec: '66W 有线 · 50W 无线',
    seriesTag: 'Mate 60 系列'
  },

  // === 折叠屏系列 (Mate X / Pocket) ===
  {
    modelPrefixes: ['GRL-AL20'],
    nameKeywords: ['mate xts'],
    chipName: '麒麟 9020',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 920 GPU',
    batteryTypicalMah: 5600,
    chargingSpec: '66W 有线 · 50W 无线',
    seriesTag: 'Mate XT 三折叠系列'
  },
  {
    modelPrefixes: ['GRL-'],
    nameKeywords: ['mate xt'],
    chipName: '麒麟 9010',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 5600,
    chargingSpec: '66W 有线 · 50W 无线',
    seriesTag: 'Mate XT 三折叠系列'
  },
  {
    modelPrefixes: ['ICL-'],
    nameKeywords: ['mate x6'],
    chipName: '麒麟 9020',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 920 GPU',
    batteryTypicalMah: 5110,
    chargingSpec: '66W 有线 · 50W 无线',
    seriesTag: 'Mate X 系列'
  },
  {
    modelPrefixes: ['ALT-'],
    nameKeywords: ['mate x5'],
    chipName: '麒麟 9000S',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 5060,
    chargingSpec: '66W 有线 · 50W 无线',
    seriesTag: 'Mate X 系列'
  },
  {
    modelPrefixes: ['LEM-'],
    nameKeywords: ['pocket 2'],
    chipName: '麒麟 9000S',
    chipDetail: '华为自研 8 核 12 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 4520,
    chargingSpec: '66W 有线 · 40W 无线',
    seriesTag: 'Pocket 系列'
  },

  // === nova 12 / 13 / 14 系列 ===
  {
    modelPrefixes: [],
    nameKeywords: ['nova 14 ultra', 'nova 14 pro'],
    chipName: '麒麟 8020',
    chipDetail: '华为自研八核 SoC · 马良 GPU',
    batteryTypicalMah: 5500,
    chargingSpec: '100W 有线快充',
    seriesTag: 'nova 14 系列'
  },
  {
    modelPrefixes: [],
    nameKeywords: ['nova 14'],
    chipName: '麒麟 8000',
    chipDetail: '华为自研八核 SoC · Mali-G610 GPU',
    batteryTypicalMah: 5500,
    chargingSpec: '66W 有线快充',
    seriesTag: 'nova 14 系列'
  },
  {
    modelPrefixes: [],
    nameKeywords: ['nova 13 pro', 'nova 13'],
    chipName: '麒麟 8000',
    chipDetail: '华为自研八核 SoC · Mali-G610 GPU',
    batteryTypicalMah: 5000,
    chargingSpec: '100W 有线快充',
    seriesTag: 'nova 13 系列'
  },
  {
    modelPrefixes: [],
    nameKeywords: ['nova 12 ultra'],
    chipName: '麒麟 9000SL',
    chipDetail: '华为自研 6 核 9 线程 · Maleoon 910 GPU',
    batteryTypicalMah: 4600,
    chargingSpec: '100W 有线快充',
    seriesTag: 'nova 12 系列'
  },
  {
    modelPrefixes: [],
    nameKeywords: ['nova 12 pro'],
    chipName: '麒麟 8000',
    chipDetail: '华为自研八核 SoC · Mali-G610 GPU',
    batteryTypicalMah: 4600,
    chargingSpec: '100W 有线快充',
    seriesTag: 'nova 12 系列'
  },

  // === MatePad 平板系列 ===
  {
    modelPrefixes: ['PCE-', 'WEB-'],
    nameKeywords: ['matepad pro 13.2'],
    chipName: '麒麟 9000W / T92',
    chipDetail: '华为平板旗舰 SoC · 马良 GPU',
    batteryTypicalMah: 10100,
    chargingSpec: '88W–100W 有线快充',
    seriesTag: 'MatePad Pro 系列'
  },
  {
    modelPrefixes: ['MRO-'],
    nameKeywords: ['matepad pro 12.2'],
    chipName: '麒麟 T91',
    chipDetail: '华为平板旗舰 SoC · 马良 GPU',
    batteryTypicalMah: 10100,
    chargingSpec: '100W 有线快充',
    seriesTag: 'MatePad Pro 系列'
  },
  {
    modelPrefixes: ['BKY-'],
    nameKeywords: ['matepad air'],
    chipName: '麒麟 9000W',
    chipDetail: '华为自研平板 SoC · Maleoon 910 GPU',
    batteryTypicalMah: 10100,
    chargingSpec: '66W 有线快充',
    seriesTag: 'MatePad Air 系列'
  },
  {
    modelPrefixes: ['TGR-'],
    nameKeywords: ['matepad 11.5'],
    chipName: '麒麟 9000WL',
    chipDetail: '华为自研平板 SoC · Maleoon 910 GPU',
    batteryTypicalMah: 8800,
    chargingSpec: '22.5W 有线充电',
    seriesTag: 'MatePad 系列'
  }
];

/**
 * 规范化系统 deviceInfo.chipType 返回值（如 "Kirin 9030 Pro" / "Kirin9020"）
 */
export function normalizeChipType(rawChip: string): string {
  const cleaned = (rawChip || '').trim();
  if (!cleaned || cleaned.toLowerCase() === 'unknown' || cleaned.toLowerCase() === 'default' || cleaned === 'N/A') {
    return '';
  }
  const kirinMatch = cleaned.match(/^kirin[\s_-]*([0-9a-zA-Z]+(?:\s*(?:pro|ultra|max|lite|s|sl|e|a|w|wl))?)$/i);
  if (kirinMatch && kirinMatch[1]) {
    const suffix = kirinMatch[1].replace(/\s+/g, ' ').trim();
    return `麒麟 ${suffix}`;
  }
  if (/^snapdragon/i.test(cleaned)) {
    return cleaned.replace(/^snapdragon\s*/i, '骁龙 ');
  }
  return cleaned;
}

/**
 * 综合系统原生 chipType、机型代码 productModel、商用名 marketName 与实测内存，解析设备硬件规格
 */
export function resolveDeviceSpec(
  marketName: string,
  productModel: string,
  rawChipType: string,
  totalRamGb: number
): DeviceHardwareSpec {
  const modelUpper = (productModel || '').trim().toUpperCase();
  const nameLower = (marketName || '').trim().toLowerCase();
  const sysChip = normalizeChipType(rawChipType);

  let matched: HuaweiModelEntry | undefined = undefined;

  // 1. 优先精确/前缀匹配入网型号代码（如 SGT-AL10 / ALN-AL00 / HBN-AL80）
  if (modelUpper !== '') {
    for (let i = 0; i < HUAWEI_MODEL_DB.length; i++) {
      const entry = HUAWEI_MODEL_DB[i];
      for (let j = 0; j < entry.modelPrefixes.length; j++) {
        if (modelUpper.startsWith(entry.modelPrefixes[j])) {
          matched = entry;
          break;
        }
      }
      if (matched) break;
    }
  }

  // 2. 其次按商用机型名关键字匹配（越具体排在越前）
  if (!matched && nameLower !== '') {
    for (let i = 0; i < HUAWEI_MODEL_DB.length; i++) {
      const entry = HUAWEI_MODEL_DB[i];
      for (let j = 0; j < entry.nameKeywords.length; j++) {
        if (nameLower.includes(entry.nameKeywords[j])) {
          matched = entry;
          break;
        }
      }
      if (matched) break;
    }
  }

  if (matched) {
    let resolvedChip = matched.chipName;
    if (matched.chipNameHighRam && matched.highRamThresholdGb && totalRamGb >= matched.highRamThresholdGb) {
      resolvedChip = matched.chipNameHighRam;
    }
    // 若系统原生 API 21+ 返回了更精确的芯片名称（如直接含 "麒麟" 或具体型号），优先使用系统值
    const useSystemChip = sysChip !== '' && !/^hi\d+/i.test(sysChip) && !/^arm/i.test(sysChip);
    return {
      chipName: useSystemChip ? sysChip : resolvedChip,
      chipDetail: matched.chipDetail,
      chipSource: useSystemChip ? 'system' : 'matched',
      batteryTypicalMah: matched.batteryTypicalMah,
      chargingSpec: matched.chargingSpec,
      seriesTag: matched.seriesTag
    };
  }

  if (sysChip !== '') {
    return {
      chipName: sysChip,
      chipDetail: '由 HarmonyOS 系统 chipType 接口直接识别',
      chipSource: 'system',
      batteryTypicalMah: 0,
      chargingSpec: '',
      seriesTag: 'HarmonyOS 设备'
    };
  }

  return {
    chipName: '未知处理器',
    chipDetail: '当前系统未直接开放芯片代号且未命中内置机型库',
    chipSource: 'fallback',
    batteryTypicalMah: 0,
    chargingSpec: '',
    seriesTag: 'HarmonyOS 设备'
  };
}

/**
 * 将 /proc/meminfo 的 MemTotal (KB) 估算为常见标称运行内存档位（GB）
 * 例如实测 15.1 GB → 标称 16 GB，实测 11.2 GB → 标称 12 GB
 */
export function snapRamTierGb(totalMemKb: number): number {
  if (!Number.isFinite(totalMemKb) || totalMemKb <= 0) {
    return 0;
  }
  const actualGib = totalMemKb / (1024 * 1024);
  const tiers: number[] = [4, 6, 8, 12, 16, 20, 24, 32];
  for (let i = 0; i < tiers.length; i++) {
    if (actualGib <= tiers[i] + 0.4) {
      return tiers[i];
    }
  }
  return Math.ceil(actualGib);
}

/**
 * 将用户数据分区总字节数估算为标称机身存储档位（128 GB / 256 GB / 512 GB / 1 TB 等）
 */
export function snapStorageTierLabel(totalBytes: number): string {
  if (!Number.isFinite(totalBytes) || totalBytes <= 0) {
    return '未知';
  }
  const actualGb = totalBytes / (1000 * 1000 * 1000);
  const tiers: number[] = [64, 128, 256, 512, 1024, 2048];
  for (let i = 0; i < tiers.length; i++) {
    if (actualGb <= tiers[i] * 1.04) {
      return tiers[i] >= 1024 ? `${tiers[i] / 1024} TB` : `${tiers[i]} GB`;
    }
  }
  return `${Math.round(actualGb)} GB`;
}

export function formatBytesGb(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes < 0) {
    return '--';
  }
  const gb = bytes / (1000 * 1000 * 1000);
  if (gb >= 1000) {
    return `${(gb / 1000).toFixed(2)} TB`;
  }
  return `${gb.toFixed(1)} GB`;
}

export function formatKbGb(kb: number): string {
  if (!Number.isFinite(kb) || kb < 0) {
    return '--';
  }
  return `${(kb / (1024 * 1024)).toFixed(2)} GB`;
}
