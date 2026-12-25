import { uiMaterial } from '@kit.ArkUI';
import AppState from '../../core/store/AppState';

/**
 * HarmonyOS API 26+ Apple 级液态玻璃（Liquid Glass）视觉材质工厂与组件。
 *
 * 浅色模式清透琉璃白，深色模式沉稳曜石蓝玻璃（#141C2B / 深海同济蓝 #153B7A→#0B2046），
 * 兼顾光学折射质感与夜间护眼高对比度。
 */

export type GlassVariant = 'card' | 'thin' | 'pill' | 'hero';

export function buildLiquidMaterial(
  isDark: boolean,
  variant: GlassVariant = 'card',
  interactive: boolean = false
): uiMaterial.ImmersiveMaterial {
  let style = uiMaterial.ImmersiveStyle.REGULAR;
  let tint: string;
  if (variant === 'pill') {
    style = uiMaterial.ImmersiveStyle.ULTRA_THIN;
    tint = isDark ? '#30101A2E' : '#26FFFFFF';
  } else if (variant === 'thin') {
    style = uiMaterial.ImmersiveStyle.THIN;
    tint = isDark ? '#8C142034' : '#6BFFFFFF';
  } else if (variant === 'hero') {
    style = uiMaterial.ImmersiveStyle.THIN;
    tint = isDark ? '#CC113068' : '#CC0F56BE';
  } else {
    style = uiMaterial.ImmersiveStyle.REGULAR;
    tint = isDark ? '#A6141C2B' : '#80FFFFFF';
  }
  return new uiMaterial.ImmersiveMaterial({
    style: style,
    materialColor: tint,
    applyShadow: true,
    interactive: interactive,
    lightEffect: {
      color: isDark ? '#3D60A5FA' : '#CCFFFFFF'
    }
  });
}

export function glassFallbackEffect(isDark: boolean, variant: GlassVariant = 'card'): BackgroundEffectOptions {
  if (variant === 'pill') {
    return {
      radius: 40,
      saturation: isDark ? 1.85 : 2.1,
      brightness: isDark ? 1.05 : 1.08,
      color: isDark ? '#3B101A2E' : '#36FFFFFF'
    };
  }
  if (variant === 'thin') {
    return {
      radius: 28,
      saturation: isDark ? 1.4 : 1.85,
      brightness: isDark ? 1.0 : 1.05,
      color: isDark ? '#9E142034' : '#78FFFFFF'
    };
  }
  if (variant === 'hero') {
    return {
      radius: 26,
      saturation: isDark ? 1.45 : 1.7,
      brightness: isDark ? 1.0 : 1.04,
      color: isDark ? '#D9113068' : '#CC0E52B8'
    };
  }
  return {
    radius: 32,
    saturation: isDark ? 1.4 : 1.8,
    brightness: isDark ? 1.0 : 1.04,
    color: isDark ? '#B8141C2B' : '#94FFFFFF'
  };
}

export function glassInnerHighlightTop(isDark: boolean, variant: GlassVariant = 'card'): string {
  if (variant === 'hero') {
    return isDark ? '#1F60A5FA' : '#3BFFFFFF';
  }
  return isDark ? '#1260A5FA' : '#80FFFFFF';
}

export function glassShadowOptions(isDark: boolean, variant: GlassVariant = 'card'): ShadowOptions {
  if (variant === 'hero') {
    return {
      radius: 26,
      color: isDark ? '#70040B18' : '#300B4EA2',
      offsetX: 0,
      offsetY: 10
    };
  }
  return {
    radius: variant === 'pill' ? 20 : 24,
    color: isDark ? '#66000510' : '#140B4EA2',
    offsetX: 0,
    offsetY: variant === 'pill' ? 5 : 8
  };
}

@ComponentV2
export struct LiquidGlassCard {
  @Param cardRadius: number = 22;
  @Param cardPadding: Padding | number = 16;
  @Param variant: GlassVariant = 'card';
  @Param interactive: boolean = false;
  @Event onCardClick: () => void = () => {};
  @BuilderParam content: () => void;

  private useImmersive(): boolean {
    try {
      return uiMaterial.isImmersiveMaterialSupported();
    } catch (_e) {
      return false;
    }
  }

  private innerGradientColors(): Array<[ResourceColor, number]> {
    if (this.variant === 'hero' && AppState.isDark) {
      return [['#E0153B7A', 0.0], ['#E00B2046', 1.0]];
    }
    return [
      [glassInnerHighlightTop(AppState.isDark, this.variant), 0.0],
      ['#00FFFFFF', 0.36]
    ];
  }

  build() {
    Column() {
      // 内层：随内容自适应高度，叠加迎光面镜面折射渐变与四向倒角高光描边
      Column() {
        this.content()
      }
      .width('100%')
      .padding(this.cardPadding)
      .borderRadius(this.cardRadius)
      .linearGradient({
        angle: this.variant === 'hero' && AppState.isDark ? 135 : 180,
        colors: this.innerGradientColors()
      })
      .border({
        width: { top: 1.0, left: 0.8, right: 0.8, bottom: 0.6 },
        color: {
          top: AppState.isDark ? (this.variant === 'hero' ? '#4560A5FA' : '#38466494') : '#EEFFFFFF',
          left: AppState.isDark ? '#2B3B5580' : '#B8FFFFFF',
          right: AppState.isDark ? '#2B3B5580' : '#B8FFFFFF',
          bottom: AppState.isDark ? '#1F26344C' : '#52FFFFFF'
        }
      })
    }
    .width('100%')
    .borderRadius(this.cardRadius)
    .clip(true)
    .backgroundEffect(glassFallbackEffect(AppState.isDark, this.variant))
    .systemMaterial(
      this.useImmersive()
        ? buildLiquidMaterial(AppState.isDark, this.variant, this.interactive)
        : undefined
    )
    .shadow(glassShadowOptions(AppState.isDark, this.variant))
    .onClick(() => {
      this.onCardClick();
    })
  }
}
