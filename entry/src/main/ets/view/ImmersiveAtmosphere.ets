import { IMMERSION_STRONG, IMMERSION_WEAK } from '../utils/BgImageManager';

/**
 * 沉浸光感环境光 + 鸿蒙原生 Particle 细腻星光微粒层
 * - 全屏延伸至状态栏与导航条安全区（expandSafeArea TOP/BOTTOM），彻底消除顶部状态栏分割线
 * - 位于主内容层之后（绝不遮挡正文与卡片），使用柔光四芒星 PNG 替代硬边蓝色圆点
 */
@Component
export struct ImmersiveAtmosphere {
  @Prop level: number = 1;
  @Prop particleEnabled: boolean = true;
  @Prop isDark: boolean = false;
  @Prop previewMode: boolean = false;
  @Prop hasWallpaper: boolean = false;

  private primaryGlowOpacity(): number {
    let base: number = this.isDark ? 0.30 : 0.14;
    if (this.level === IMMERSION_STRONG) {
      base = this.isDark ? 0.52 : 0.24;
    } else if (this.level === IMMERSION_WEAK) {
      base = this.isDark ? 0.14 : 0.07;
    }
    return this.hasWallpaper ? base * 0.35 : base;
  }

  private secondaryGlowOpacity(): number {
    let base: number = this.isDark ? 0.22 : 0.10;
    if (this.level === IMMERSION_STRONG) {
      base = this.isDark ? 0.38 : 0.18;
    } else if (this.level === IMMERSION_WEAK) {
      base = this.isDark ? 0.09 : 0.04;
    }
    return this.hasWallpaper ? base * 0.35 : base;
  }

  private topGradientHeight(): string {
    if (this.previewMode) {
      return '100%';
    }
    if (this.level === IMMERSION_STRONG) {
      return '42%';
    }
    if (this.level === IMMERSION_WEAK) {
      return '26%';
    }
    return '34%';
  }

  @Builder
  private renderStarlightParticles(emitRate: number, starSize: number, maxAlpha: number) {
    Particle({
      particles: [
        {
          emitter: {
            particle: {
              type: ParticleType.IMAGE,
              config: {
                src: $r('app.media.particle_star'),
                size: [starSize, starSize],
                objectFit: ImageFit.Contain
              },
              count: -1,
              lifetime: 4600,
              lifetimeRange: 1400
            },
            emitRate: emitRate,
            position: [0, 0],
            size: ['100%', this.previewMode ? '100%' : '30%'],
            shape: ParticleEmitterShape.RECTANGLE
          },
          opacity: {
            range: [0.0, maxAlpha],
            updater: {
              type: ParticleUpdater.CURVE,
              config: [
                {
                  from: 0.0,
                  to: maxAlpha,
                  startMillis: 0,
                  endMillis: 1300,
                  curve: Curve.EaseIn
                },
                {
                  from: maxAlpha,
                  to: 0.0,
                  startMillis: 2900,
                  endMillis: 4600,
                  curve: Curve.EaseOut
                }
              ]
            }
          },
          scale: {
            range: [0.55, 1.05]
          },
          velocity: {
            speed: [4, 14],
            angle: [-105, -75]
          }
        }
      ]
    })
      .width('100%')
      .height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .hitTestBehavior(HitTestMode.None)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 1. 顶部无缝延伸至状态栏的同济蓝柔光层
      Column()
        .width('100%')
        .height(this.topGradientHeight())
        .linearGradient({
          angle: 180,
          colors: this.isDark
            ? [['#2563EB', 0.0], ['#0B4EA2', 0.36], ['#000B4EA2', 1.0]]
            : [['#3B8BFF', 0.0], ['#93C5FD', 0.38], ['#00EFF4FB', 1.0]]
        })
        .opacity(this.primaryGlowOpacity())
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
        .animation({ duration: 320, curve: Curve.EaseOut })
        .hitTestBehavior(HitTestMode.None)

      // 2. 右上角微光渐变层（增加光感纵深，无硬边界）
      Column()
        .width('100%')
        .height(this.topGradientHeight())
        .radialGradient({
          center: ['84%', '6%'],
          radius: this.previewMode ? '90%' : '76%',
          colors: this.isDark
            ? [['#38BDF8', 0.0], ['#1D4ED8', 0.45], ['#001D4ED8', 1.0]]
            : [['#60A5FA', 0.0], ['#BFDBFE', 0.48], ['#00EFF4FB', 1.0]]
        })
        .opacity(this.secondaryGlowOpacity())
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
        .animation({ duration: 320, curve: Curve.EaseOut })
        .hitTestBehavior(HitTestMode.None)

      // 3. 鸿蒙原生星光微粒层（细腻冰白柔光星尘，仅在顶部天际光感区闪烁，无蓝色大圆点）
      if (this.particleEnabled) {
        if (this.level === IMMERSION_STRONG) {
          this.renderStarlightParticles(
            this.previewMode ? 8 : 4,
            this.previewMode ? 13 : 11,
            this.isDark || this.previewMode ? 0.90 : 0.72
          )
        } else if (this.level === IMMERSION_WEAK) {
          this.renderStarlightParticles(
            this.previewMode ? 3 : 1,
            this.previewMode ? 9 : 8,
            this.isDark || this.previewMode ? 0.55 : 0.40
          )
        } else {
          this.renderStarlightParticles(
            this.previewMode ? 5 : 2,
            this.previewMode ? 11 : 9,
            this.isDark || this.previewMode ? 0.75 : 0.56
          )
        }
      }
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .hitTestBehavior(HitTestMode.None)
  }
}
