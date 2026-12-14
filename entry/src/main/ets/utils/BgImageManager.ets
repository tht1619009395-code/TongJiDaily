
import UnifiedPreferences from './UnifyPreference';
import { fileIo, fileUri, ListFileOptions } from "@kit.CoreFileKit";
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { image } from '@kit.ImageKit';
import { extractPalette, PaletteSwatch, ThemePalette } from './ThemeColorExtractor';
import { ConfigurationConstant } from '@kit.AbilityKit';
import { resourceManager } from '@kit.LocalizationKit';
import { hdsMaterial } from '@kit.UIDesignKit';

export const IMMERSION_WEAK: number = 0;
export const IMMERSION_BALANCED: number = 1;
export const IMMERSION_STRONG: number = 2;

// 锁定并精调后的自定义壁纸毛玻璃参数（25% 透度 / 轻柔超薄磨砂 / 82% 基础亮度 / 深色模式自动降亮）
export const WALLPAPER_CARD_OPACITY: number = 0.75;
export const WALLPAPER_BASE_BRIGHTNESS: number = 0.82;
const WALLPAPER_MAX_LONG_EDGE: number = 1440;

export interface iPresetColor {
  lightBgColor: string;
  darkBgColor: string;
  accentColor: string;
  name: string;
}

// [浅色标题背景，深色标题背景，通用按钮和进度条背景]
export const presetColor: iPresetColor[] = [
  { lightBgColor: '#EBF2FC', darkBgColor: '#0E203B', accentColor: '#0B4EA2', name: '同济蓝'},
  { lightBgColor: '#BEDCF0', darkBgColor: '#102542', accentColor: '#4A90E2', name: '冰山蓝调'},
  { lightBgColor: '#D7CDF0', darkBgColor: '#2A3166', accentColor: '#6B5B9A', name: '深海回音'},
  { lightBgColor: '#E6E6FA', darkBgColor: '#4B0082', accentColor: '#9B6BB6', name: '薰衣草田'},
  { lightBgColor: '#ECEFF1', darkBgColor: '#263238', accentColor: '#5F7A8A', name: '冷石流云'},
  { lightBgColor: '#F8F9FA', darkBgColor: '#202124', accentColor: '#5F6368', name: '纸墨绘世'},
  { lightBgColor: '#F5D7D7', darkBgColor: '#A11616', accentColor: '#D81B60', name: '桃启绯英'},
  { lightBgColor: '#FFF0F6', darkBgColor: '#831843', accentColor: '#EC407A', name: '樱吹甜心'},
  { lightBgColor: '#FFD1D1', darkBgColor: '#822727', accentColor: '#B84D4D', name: '雪映残梅'},
  { lightBgColor: '#FFF4E0', darkBgColor: '#8B4513', accentColor: '#C37B4A', name: '古卷檀香'},
  { lightBgColor: '#FFDAB9', darkBgColor: '#B94E2E', accentColor: '#E07A4F', name: '落日熔金'},
  { lightBgColor: '#FFF9C4', darkBgColor: '#F57F17', accentColor: '#F9A825', name: '流光掠影'},
  { lightBgColor: '#FAFAD2', darkBgColor: '#7A5B00', accentColor: '#B8860B', name: '雨润杏帘'},
  { lightBgColor: '#BEF0C8', darkBgColor: '#556B2F', accentColor: '#7C9C5E', name: '森屿青柠'},
  { lightBgColor: '#F0FFF0', darkBgColor: '#1B5E20', accentColor: '#4C8B4C', name: '竹林月夜'},
  { lightBgColor: '#E0F7FA', darkBgColor: '#006064', accentColor: '#2C8B9A', name: '青琉碧落'}
];

// 深色模式下背景图的目标平均亮度（0-255）与自动调节系数下限
const DARK_TARGET_LUMINANCE: number = 90;
const DARK_MIN_FACTOR: number = 0.3;

/**
 * 深色模式判定的纯函数版：不改动单例缓存，供设置页预览按未应用的目标模式推算。
 * 与 syncDarkMode 判定逻辑保持同源，确保预览与确认应用后的效果一致
 * @param colorMode 目标颜色模式（ConfigurationConstant.ColorMode）
 * @param context 上下文，仅“跟随系统”时用于读取当前配置
 * @returns 是否处于深色模式
 */
export function resolveDarkMode(colorMode: number, context: Context): boolean {
  if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK)
    return true;
  if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT)
    return false;
  try {
    return context.getApplicationContext().resourceManager.getConfigurationSync().colorMode
      === resourceManager.ColorMode.DARK;
  } catch {
    return false;
  }
}

/**
 * 亮度调节系数的纯函数版，darkMode 由调用方传入（单例方法与设置页预览共用）
 * @param avgBrightness 图片平均亮度（0-255），未测量时传-1
 * @param enabled 是否启用自动降低亮度
 * @param darkMode 是否处于深色模式
 * @returns 亮度系数（DARK_MIN_FACTOR到1之间），浅色模式或未启用时返回1
 */
export function computeAutoBrightFactor(avgBrightness: number, enabled: boolean, darkMode: boolean): number {
  if (!enabled || !darkMode || avgBrightness < 0)
    return 1;
  return Math.max(DARK_MIN_FACTOR, Math.min(1, DARK_TARGET_LUMINANCE / avgBrightness));
}

// 中色目标明度（HSL的L取值0-1）：主色过亮/过暗时先校准到此值，再派生深浅背景色
const MID_TARGET_LIGHTNESS: number = 0.55;

/**
 * 解析'#RRGGBB'格式的颜色字符串
 * @returns [r, g, b] 分量数组，各分量取值0-255
 */
function hexToRgb(hex: string): number[] {
  const value: number = parseInt(hex.slice(1), 16);
  return [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF];
}

/**
 * RGB分量（0-255）转'#RRGGBB'颜色字符串
 */
function rgbToHex(r: number, g: number, b: number): string {
  const toHex = (v: number): string => {
    const hex: string = Math.round(Math.min(255, Math.max(0, v))).toString(16);
    return hex.length === 1 ? `0${hex}` : hex;
  };
  return `#${toHex(r)}${toHex(g)}${toHex(b)}`;
}

/**
 * RGB（0-255）转HSL，h/s/l分量取值均为0-1
 */
function rgbToHsl(r: number, g: number, b: number): number[] {
  const rn: number = r / 255;
  const gn: number = g / 255;
  const bn: number = b / 255;
  const max: number = Math.max(rn, gn, bn);
  const min: number = Math.min(rn, gn, bn);
  const l: number = (max + min) / 2;
  let h: number = 0;
  let s: number = 0;
  if (max !== min) {
    const d: number = max - min;
    s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
    if (max === rn)
      h = (gn - bn) / d + (gn < bn ? 6 : 0);
    else if (max === gn)
      h = (bn - rn) / d + 2;
    else
      h = (rn - gn) / d + 4;
    h /= 6;
  }
  return [h, s, l];
}

/**
 * HSL（h/s/l分量取值0-1）转'#RRGGBB'颜色字符串
 */
function hslToHex(h: number, s: number, l: number): string {
  const clampedL: number = Math.min(1, Math.max(0, l));
  const clampedS: number = Math.min(1, Math.max(0, s));
  const q: number = clampedL < 0.5 ? clampedL * (1 + clampedS) : clampedL + clampedS - clampedL * clampedS;
  const p: number = 2 * clampedL - q;
  const channel = (t: number): number => {
    let tn: number = t;
    if (tn < 0)
      tn += 1;
    if (tn > 1)
      tn -= 1;
    if (tn < 1 / 6)
      return p + (q - p) * 6 * tn;
    if (tn < 1 / 2)
      return q;
    if (tn < 2 / 3)
      return p + (q - p) * (2 / 3 - tn) * 6;
    return p;
  };
  return rgbToHex(channel(h + 1 / 3) * 255, channel(h) * 255, channel(h - 1 / 3) * 255);
}

/**
 * 0xRRGGBB整数转'#RRGGBB'颜色字符串
 */
export function rgbIntToHex(rgb: number): string {
  return rgbToHex((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF);
}

// 自定义主题三个角色的槽位下标：适中色、浅色标题背景、深色标题背景
export const SLOT_ACCENT: number = 0;
export const SLOT_LIGHT_BG: number = 1;
export const SLOT_DARK_BG: number = 2;

/**
 * 由主色派生浅色标题背景：提高明度、略降饱和度
 */
function deriveLightBgColor(r: number, g: number, b: number): string {
  const hsl: number[] = rgbToHsl(r, g, b);
  return hslToHex(hsl[0], hsl[1] * 0.85, hsl[2] + (1 - hsl[2]) * 0.65);
}

/**
 * 由主色派生深色标题背景：降低明度、略升饱和度
 */
function deriveDarkBgColor(r: number, g: number, b: number): string {
  const hsl: number[] = rgbToHsl(r, g, b);
  return hslToHex(hsl[0], Math.min(1, hsl[1] * 1.1), hsl[2] * 0.45);
}

/**
 * 由提取到的配色方案算出自定义主题的三个角色色（纯函数，不改动已应用的 customPreset）：
 * 适中色取 vibrant（缺失时取主色）；
 * 浅色/深色标题背景取 lightVibrant/darkVibrant，缺失时由适中色按HSL派生
 * @param palette 提取到的配色方案
 */
export function paletteToPresetColors(palette: ThemePalette): iPresetColor {
  const accent: PaletteSwatch = palette.vibrant ?? palette.dominant;
  return {
    name: customPreset.name,
    accentColor: rgbIntToHex(accent.rgb),
    lightBgColor: palette.lightVibrant !== undefined
      ? rgbIntToHex(palette.lightVibrant.rgb)
      : deriveLightBgColor((accent.rgb >> 16) & 0xFF, (accent.rgb >> 8) & 0xFF, accent.rgb & 0xFF),
    darkBgColor: palette.darkVibrant !== undefined
      ? rgbIntToHex(palette.darkVibrant.rgb)
      : deriveDarkBgColor((accent.rgb >> 16) & 0xFF, (accent.rgb >> 8) & 0xFF, accent.rgb & 0xFF)
  };
}

// 自定义取色主题的缺省值：从未提取过主色时色环与各处主题色展示该缺省配色
const CUSTOM_PRESET_DEFAULT: iPresetColor = {
  lightBgColor: '#F0F4F8', darkBgColor: '#1C2833', accentColor: '#78909C', name: '图色天成'// 自定义色/随心取色/画境随心
};

/**
 * 自定义取色主题项：字段为@Trace，仅在设置页确认应用后写入，写入后全应用读取这些颜色的UI随之刷新
 */
@ObservedV2
class CustomPresetColor implements iPresetColor {
  @Trace lightBgColor: string = CUSTOM_PRESET_DEFAULT.lightBgColor;
  @Trace darkBgColor: string = CUSTOM_PRESET_DEFAULT.darkBgColor;
  @Trace accentColor: string = CUSTOM_PRESET_DEFAULT.accentColor;
  @Trace name: string = CUSTOM_PRESET_DEFAULT.name;
}

export const customPreset: CustomPresetColor = new CustomPresetColor();
presetColor.push(customPreset);
// 自定义取色项固定在presetColor末尾，持久化的ThemeColor索引可能指向它
export const customPresetIndex: number = presetColor.length - 1;

// 响应式单例：字段变化直接刷新全应用读取这些字段的UI（设置页热更新的基础）
@ObservedV2
class BackgroundImage {
  @Trace pic: ResourceStr | undefined = undefined;
  @Trace picPixelMap: image.PixelMap | undefined = undefined;
  private cachedPixelMapPath: string = '';
  private decodingPixelMapPath: string = '';
  @Trace showImage: boolean = false; // 是否展示
  @Trace imgPath: string = ''; // 图片路径
  basicDir: string = '/data/storage/el2/base/files';
  @Trace blurLevel: BlurStyle | undefined = undefined;
  @Trace opacityLevel: number = WALLPAPER_CARD_OPACITY;
  @Trace backgroundBlur: boolean = false;
  @Trace themeColor: number = 0;
  @Trace autoDecBright: boolean = true; // 深色模式自动降低背景亮度（常驻开启）
  @Trace brightness: number = WALLPAPER_BASE_BRIGHTNESS;
  @Trace effectiveBrightness: number = WALLPAPER_BASE_BRIGHTNESS; // 实际显示亮度，深色模式自动调节后可能小于基础亮度
  @Trace avgBrightness: number = -1; // 图片平均亮度（0-255），-1表示未测量
  @Trace darkMode: boolean = false; // 是否处于深色模式，init/syncDarkMode时确定
  @Trace colorMode: number = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
  @Trace immersionLevel: number = IMMERSION_BALANCED; // 沉浸光感强度：0弱 / 1均衡 / 2强
  @Trace particleEnabled: boolean = true; // 鸿蒙原生粒子特效开关

  /** 供全应用 Image 直接绑定的壁纸数据源：优先复用已预解码到内存的 PixelMap（0ms 同步渲染、零卡顿） */
  get displayPic(): image.PixelMap | ResourceStr | undefined {
    return this.picPixelMap ?? this.pic;
  }

  private toAlphaColor(alpha: number, rgbHex: string): string {
    const clamped = Math.max(0.06, Math.min(0.96, alpha));
    const byteVal = Math.round(clamped * 255);
    const hex = byteVal.toString(16).toUpperCase().padStart(2, '0');
    return `#${hex}${rgbHex}`;
  }

  /** 全局卡片底色：未设背景图时为标准主题白/深灰；启用壁纸后采用 75% 奶白 / 72% 暗夜通透毛玻璃底色 */
  get cardBgColor(): ResourceColor {
    if (!this.showImage) {
      return $r('app.color.grid_background');
    }
    return this.darkMode
      ? this.toAlphaColor(0.72, '0D1729')
      : this.toAlphaColor(this.opacityLevel, 'FFFFFF');
  }

  /** 二级嵌套卡片底色（工作台 Bento 小格 / 外观选项格） */
  get innerCardBgColor(): ResourceColor {
    if (!this.showImage) {
      return this.darkMode ? '#16243A' : '#F4F8FF';
    }
    return this.darkMode
      ? this.toAlphaColor(0.62, '15233A')
      : this.toAlphaColor(0.62, 'FFFFFF');
  }

  /** 卡片内浅色信息区底色（状态栏 / 搜索框 / 分组内框） */
  get subtleBgColor(): ResourceColor {
    if (!this.showImage) {
      return $r('app.color.normal_background');
    }
    return this.darkMode
      ? this.toAlphaColor(0.54, '0B1322')
      : this.toAlphaColor(0.54, 'FFFFFF');
  }

  /** 卡片轻柔磨砂等级：使用最轻量的 COMPONENT_ULTRA_THIN 柔化底层插画线条干扰，兼顾通透美感与文字清晰度 */
  get cardBlurStyle(): BlurStyle | undefined {
    if (!this.showImage) {
      return undefined;
    }
    return BlurStyle.COMPONENT_ULTRA_THIN;
  }

  /** 子页面标题栏模糊等级：保持无实时模糊，避免顶部出现暗灰横条 */
  get titleBarBlurStyle(): BlurStyle | undefined {
    return undefined;
  }

  /** 晶莹玻璃高光细描边颜色（清晰勾勒卡片边界，防止在亮色壁纸上边缘融化） */
  get cardBorderColor(): ResourceColor {
    if (!this.showImage) {
      return Color.Transparent;
    }
    return this.darkMode ? '#47FFFFFF' : '#E0FFFFFF';
  }

  get cardBorderWidth(): number {
    return this.showImage ? 0.9 : 0;
  }

  /** 子页面（NavDestination）不透明底色：开启壁纸时与 NavWallpaperBackdrop 配合彻底隔离下层页面 */
  get pageBgColor(): ResourceColor {
    return this.showImage ? $r('app.color.pure_white_or_black') : $r('app.color.normal_background');
  }

  /** 子页面标题栏底色：开启壁纸后使用清透高可读玻璃底色，无暗色横条且文字清晰 */
  get navTitleBgColor(): ResourceColor {
    if (!this.showImage) {
      return this.titleBackgroundColor;
    }
    return this.darkMode ? '#CC0D1729' : '#CCFFFFFF';
  }

  getHdsMaterialLevel(): hdsMaterial.MaterialLevel {
    if (this.immersionLevel === IMMERSION_STRONG) {
      return hdsMaterial.MaterialLevel.EXQUISITE;
    }
    if (this.immersionLevel === IMMERSION_WEAK) {
      return hdsMaterial.MaterialLevel.SMOOTH;
    }
    return hdsMaterial.MaterialLevel.GENTLE;
  }

  getHdsMaterialType(): hdsMaterial.MaterialType {
    return hdsMaterial.MaterialType.IMMERSIVE;
  }

  setImmersionLevel(level: number): void {
    const clamped = Math.max(IMMERSION_WEAK, Math.min(IMMERSION_STRONG, Math.trunc(level)));
    this.immersionLevel = clamped;
    UnifiedPreferences.putSync('ImmersionLevel', clamped);
  }

  setParticleEnabled(enabled: boolean): void {
    this.particleEnabled = enabled;
    UnifiedPreferences.putSync('ParticleEnabled', enabled);
  }

  /**
   * 标题栏背景色：按当前主题索引与深浅色模式取presetColor对应列，索引钳制防越界。
   * themeColor与darkMode均为@Trace，主题或深浅色变化时UI自动刷新
   */
  get titleBackgroundColor(): string {
    const index: number = Math.min(presetColor.length - 1, Math.max(0, Math.trunc(this.themeColor)));
    return this.darkMode ? presetColor[index].darkBgColor : presetColor[index].lightBgColor;
  }

  @Trace avatar: ResourceStr = $r('app.media.avatar_placeholder');
  avatarPath: string = '';
  /**
   * 初始化
   * @param context 传入上下文
   */
  async init(context: Context) {
    // 变量初始化
    this.showImage = UnifiedPreferences.getBoolSync('ShowImage', false);
    this.imgPath = UnifiedPreferences.getSync('ImagePath', '');
    this.backgroundBlur = UnifiedPreferences.getBoolSync('BackgroundBlur', true);
    // 统一锁定为同济蓝默认主题色，确保全应用视觉风格高度一致
    this.themeColor = 0;
    this.immersionLevel = Math.max(
      IMMERSION_WEAK,
      Math.min(IMMERSION_STRONG, UnifiedPreferences.getNumberSync('ImmersionLevel', IMMERSION_BALANCED))
    );
    this.particleEnabled = UnifiedPreferences.getBoolSync('ParticleEnabled', true);
    this.restoreCustomPreset();
    this.autoDecBright = UnifiedPreferences.getBoolSync('AutoDecBright', true);
    this.avgBrightness = UnifiedPreferences.getNumberSync('ImageAvgBrightness', -1);
    this.colorMode = UnifiedPreferences.getNumberSync('ColorMode', ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    this.avatarPath = UnifiedPreferences.getSync('AvatarPath', '');

    // 路径检验
    try {
      if (this.imgPath === '' || !fileIo.accessSync(this.imgPath))
        this.showImage = false;
    } catch {
      this.showImage = false;
    }
    this.syncDarkMode(context);
    if (this.showImage && this.avgBrightness < 0) {
      // 旧版本设置的图片没有亮度记录，后台补测一次并缓存
      this.updateAvgBrightness(this.imgPath);
    }

    if (this.avatarPath !== '') {
      this.avatar = fileUri.getUriFromPath(this.avatarPath);
    }
    this.basicDir = context.filesDir;
    this.refreshDisplay();
  }

  /**
   * 同步深色模式缓存。手动 setColorMode 后收不到 onConfigurationUpdate，
   * 热更新颜色模式后需调用此方法刷新 darkMode 供自动降亮等逻辑判断
   * @param context 上下文，仅"跟随系统"时用于读取当前配置
   */
  syncDarkMode(context: Context) {
    this.darkMode = resolveDarkMode(this.colorMode, context);
    if (this.showImage) {
      this.effectiveBrightness = this.brightness * this.autoBrightFactor(this.avgBrightness, true);
    }
  }

  /**
   * 依据当前字段值重算显示状态并预解码屏幕尺寸 PixelMap，消除二级页面切入时的白屏延迟与掉帧。
   */
  refreshDisplay() {
    if (this.showImage && this.imgPath !== '') {
      this.pic = fileUri.getUriFromPath(this.imgPath);
      this.blurLevel = BlurStyle.COMPONENT_ULTRA_THIN;
      this.backgroundBlur = true;
      this.opacityLevel = WALLPAPER_CARD_OPACITY;
      this.autoDecBright = true;
      this.brightness = WALLPAPER_BASE_BRIGHTNESS;
      this.effectiveBrightness = this.brightness * this.autoBrightFactor(this.avgBrightness, true);
      void this.preloadWallpaperPixelMap(this.imgPath);
    } else {
      this.pic = undefined;
      this.releaseWallpaperPixelMap();
      this.blurLevel = undefined;
      this.opacityLevel = 1;
    }
  }

  private releaseWallpaperPixelMap(): void {
    const oldPm = this.picPixelMap;
    this.picPixelMap = undefined;
    this.cachedPixelMapPath = '';
    this.decodingPixelMapPath = '';
    if (oldPm !== undefined) {
      setTimeout(() => {
        oldPm.release().catch(() => {});
      }, 600);
    }
  }

  /**
   * 将静态壁纸预解码为适配手机屏幕分辨率的共享 PixelMap（最长边 <= 1440px）。
   * 若为动图（frameCount > 1）则保留 URI 播放动画。
   */
  async preloadWallpaperPixelMap(filePath: string): Promise<void> {
    if (filePath === '' || !this.showImage) {
      return;
    }
    if (this.cachedPixelMapPath === filePath && this.picPixelMap !== undefined) {
      return;
    }
    if (this.decodingPixelMapPath === filePath) {
      return;
    }
    this.decodingPixelMapPath = filePath;
    let imageSource: image.ImageSource | undefined = undefined;
    try {
      imageSource = image.createImageSource(filePath);
      const frameCount = await imageSource.getFrameCount();
      if (frameCount > 1) {
        // 动图直接走 fileUri，确保动画正常播放
        if (this.decodingPixelMapPath === filePath) {
          this.releaseWallpaperPixelMap();
          this.cachedPixelMapPath = filePath;
        }
        return;
      }
      const info = await imageSource.getImageInfo();
      const srcW = Math.max(1, info.size.width);
      const srcH = Math.max(1, info.size.height);
      const longEdge = Math.max(srcW, srcH);
      const scale = longEdge > WALLPAPER_MAX_LONG_EDGE ? (WALLPAPER_MAX_LONG_EDGE / longEdge) : 1;
      const targetW = Math.max(1, Math.round(srcW * scale));
      const targetH = Math.max(1, Math.round(srcH * scale));
      const newPm = await imageSource.createPixelMap({
        desiredSize: { width: targetW, height: targetH },
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888
      });
      if (this.showImage && this.imgPath === filePath) {
        const oldPm = this.picPixelMap;
        this.picPixelMap = newPm;
        this.cachedPixelMapPath = filePath;
        if (oldPm !== undefined && oldPm !== newPm) {
          setTimeout(() => {
            oldPm.release().catch(() => {});
          }, 600);
        }
      } else {
        newPm.release().catch(() => {});
      }
    } catch (error) {
      console.error(`Preload wallpaper PixelMap failed: ${JSON.stringify(error)}`);
    } finally {
      if (this.decodingPixelMapPath === filePath) {
        this.decodingPixelMapPath = '';
      }
      if (imageSource !== undefined) {
        imageSource.release().catch(() => {});
      }
    }
  }

  /**
   * 清理除保留路径外的背景图文件（背景图文件名带时间戳，替换后需删除旧文件）
   * @param keepPath 保留的背景图完整路径
   */
  cleanBackgroundFiles(keepPath: string) {
    try {
      const listFileOption: ListFileOptions = {
        filter: { displayName: ['backgroundImage*'] }
      };
      fileIo.listFileSync(this.basicDir, listFileOption).forEach((value) => {
        const filePath = `${this.basicDir}/${value}`;
        if (filePath !== keepPath) {
          try {
            fileIo.unlinkSync(filePath);
          } catch (e) {
            console.error('Failed to delete old background image');
          }
        }
      });
    } catch (e) {
      console.error('Failed to list background images');
    }
  }

  deleteBackgroundImage() {
    if (this.imgPath !== '' && fileIo.accessSync(this.imgPath)) {
      try {
        fileIo.unlinkSync(this.imgPath);
      } catch (e) {
        console.error('Failed to delete file');
      }
    }
    this.imgPath = '';
    this.showImage = false;
    this.avgBrightness = -1;
    this.releaseWallpaperPixelMap();
    UnifiedPreferences.putSync('ImagePath', '', false);
    UnifiedPreferences.putSync('ShowImage', false, false);
    UnifiedPreferences.putSync('ImageAvgBrightness', -1, false);
    UnifiedPreferences.flush();
  }

  async pickAvatar() {
    try {
      const photoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      photoSelectOptions.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      photoSelectOptions.maxSelectNumber = 1;
      const photoPicker = new photoAccessHelper.PhotoViewPicker();
      const photoSelectResult: photoAccessHelper.PhotoSelectResult = await photoPicker.select(photoSelectOptions);
      if (photoSelectResult.photoUris[0] !== undefined) {
        // 删除旧的
        const listFileOption: ListFileOptions = {
          filter: { displayName: ['avatarImage_*'] }
        };
        fileIo.listFileSync(this.basicDir, listFileOption).forEach((value, index) => {
          fileIo.unlinkSync(`${this.basicDir}/${value}`);
        });
        const oriImgPath = new fileUri.FileUri(photoSelectResult.photoUris[0]).path;
        this.avatarPath = this.basicDir + `/avatarImage_${Date.now()}`;
        fileIo.copyFileSync(oriImgPath, this.avatarPath);
        this.avatar = fileUri.getUriFromPath(this.avatarPath);
        UnifiedPreferences.putSync('AvatarPath', this.avatarPath);
      }
    } catch (error) {
      console.error(`PhotoViewPicker failed: ${JSON.stringify(error)}`);
    }
  }

  deleteAvatar() {
    if (this.avatarPath !== '') {
      try {
        fileIo.unlinkSync(this.avatarPath);
      } catch (e) {
        console.error('Failed to delete file');
      }
    }
    this.avatar = $r('app.media.avatar_placeholder');
    UnifiedPreferences.putSync('AvatarPath', '');
  }

  /**
   * 计算深色模式下的亮度调节系数：图片越亮降得越多，本身足够暗的图片不调节
   * @param avgBrightness 图片平均亮度（0-255），未测量时传-1
   * @param enabled 是否启用自动降低亮度
   * @returns 亮度系数（DARK_MIN_FACTOR到1之间），浅色模式或未启用时返回1
   */
  autoBrightFactor(avgBrightness: number, enabled: boolean): number {
    return computeAutoBrightFactor(avgBrightness, enabled, this.darkMode);
  }

  /**
   * 测量图片平均亮度并持久化，完成后重算显示状态使自动亮度即时生效
   */
  async updateAvgBrightness(filePath: string): Promise<void> {
    try {
      this.avgBrightness = await this.calculateBrightnessByDownSample(filePath);
      UnifiedPreferences.putSync('ImageAvgBrightness', this.avgBrightness);
      this.refreshDisplay();
    } catch (error) {
      console.error(`Failed to calculate image brightness: ${JSON.stringify(error)}`);
    }
  }

  async calculateBrightnessByDownSample(filePath: string): Promise<number> {
    // 创建ImageSource
    const imageSource: image.ImageSource = image.createImageSource(filePath);

    try {
      // 设置下采样参数，将图片缩小到最大200x200，显著减少内存占用
      const decodingOptions: image.DecodingOptions = {
        desiredSize: { width: 200, height: 200 },
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
      };

      // 异步创建PixelMap
      const pixelMap: image.PixelMap = await imageSource.createPixelMap(decodingOptions);

      try {
        // 获取图片信息
        const imageInfo: image.ImageInfo = await pixelMap.getImageInfo();
        const width: number = imageInfo.size.width;
        const height: number = imageInfo.size.height;

        // 准备像素缓冲区，readPixels对非YUV格式按BGRA_8888存入，每像素4字节
        const bufferSize: number = width * height * 4;
        const buffer: ArrayBuffer = new ArrayBuffer(bufferSize);
        const area: image.PositionArea = {
          pixels: buffer,
          offset: 0,
          stride: width * 4, // 每行字节数
          region: { size: { width: width, height: height }, x: 0, y: 0 }
        };

        // 读取全部像素数据
        await pixelMap.readPixels(area);

        // 计算平均亮度
        const pixelData: Uint8Array = new Uint8Array(buffer);
        let totalBrightness: number = 0;
        const pixelCount: number = width * height;

        for (let i: number = 0; i < pixelCount; i++) {
          const base: number = i * 4;
          // BGRA_8888格式：B在前，G其次，R再次，A最后
          const b: number = pixelData[base];
          const g: number = pixelData[base + 1];
          const r: number = pixelData[base + 2];
          // ITU-R BT.601 亮度公式
          const brightness: number = 0.299 * r + 0.587 * g + 0.114 * b;
          totalBrightness += brightness;
        }

        const averageBrightness: number = totalBrightness / pixelCount;
        console.info(`平均亮度: ${averageBrightness.toFixed(2)}`);
        return averageBrightness;
      } finally {
        // 确保释放PixelMap内存
        await pixelMap.release();
      }
    } finally {
      // 确保释放ImageSource内存
      await imageSource.release();
    }
  }

  /**
   * 提取图片配色方案：下采样解码后交给 ThemeColorExtractor 做颜色量化与选色
   * @param filePath 图片完整路径
   * @returns 配色方案（主色与6个语义色），失败时抛出异常
   */
  async extractThemePalette(filePath: string): Promise<ThemePalette> {
    const imageSource: image.ImageSource = image.createImageSource(filePath);
    try {
      // 下采样解码，配色统计无需原图分辨率，显著减少内存占用
      const decodingOptions: image.DecodingOptions = {
        desiredSize: { width: 128, height: 128 },
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
      };
      const pixelMap: image.PixelMap = await imageSource.createPixelMap(decodingOptions);
      try {
        const imageInfo: image.ImageInfo = await pixelMap.getImageInfo();
        const width: number = imageInfo.size.width;
        const height: number = imageInfo.size.height;
        const buffer: ArrayBuffer = new ArrayBuffer(width * height * 4);
        const area: image.PositionArea = {
          pixels: buffer,
          offset: 0,
          stride: width * 4, // 每行字节数
          region: { size: { width: width, height: height }, x: 0, y: 0 }
        };
        // readPixels对非YUV格式按BGRA_8888存入，每像素4字节
        await pixelMap.readPixels(area);
        return extractPalette(new Uint8Array(buffer), width * height);
      } finally {
        await pixelMap.release();
      }
    } finally {
      await imageSource.release();
    }
  }

  /**
   * 确认应用自定义取色：把三色写入 customPreset（@Trace），全应用读取自定义项的UI随之刷新
   * @param colors 确认后的配色
   */
  applyCustomPreset(colors: iPresetColor) {
    customPreset.accentColor = colors.accentColor;
    customPreset.lightBgColor = colors.lightBgColor;
    customPreset.darkBgColor = colors.darkBgColor;
  }

  /**
   * 从持久化设置恢复自定义取色主题项：应用初始化时调用，
   * 保证自定义项与最后一次应用的取色一致
   */
  restoreCustomPreset() {
    const accent: string = UnifiedPreferences.getSync('CustomThemeAccent', '');
    if (accent === '') {
      customPreset.lightBgColor = CUSTOM_PRESET_DEFAULT.lightBgColor;
      customPreset.darkBgColor = CUSTOM_PRESET_DEFAULT.darkBgColor;
      customPreset.accentColor = CUSTOM_PRESET_DEFAULT.accentColor;
      return;
    }
    // 旧版本只持久化主色，深浅背景按HSL派生；新版本直接恢复提取时的配色
    const rgb: number[] = hexToRgb(accent);
    const lightBg: string = UnifiedPreferences.getSync('CustomThemeLightBg', '');
    const darkBg: string = UnifiedPreferences.getSync('CustomThemeDarkBg', '');
    customPreset.accentColor = accent;
    customPreset.lightBgColor = lightBg !== '' ? lightBg : deriveLightBgColor(rgb[0], rgb[1], rgb[2]);
    customPreset.darkBgColor = darkBg !== '' ? darkBg : deriveDarkBgColor(rgb[0], rgb[1], rgb[2]);
  }
}

export default new BackgroundImage();