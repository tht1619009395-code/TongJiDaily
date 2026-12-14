import { IMMERSION_STRONG, IMMERSION_WEAK } from '../utils/BgImageManager';

/**
 * 沉浸光感环境光 + 鸿蒙原生 Particle 粒子特效层
 * 强 / 均衡 / 弱三档联动环境光晕与原生 GPU 粒子密度、透明度及半径
 */
@Component
export struct ImmersiveAtmosphere {
  @Prop level: number = 1;
  @Prop particleEnabled: boolean = true;
  @Prop isDark: boolean = false;
  @Prop previewMode: boolean = false;

  private primaryGlowOpacity(): number {
    if (this.level === IMMERSION_STRONG) {
      return this.isDark ? 0.56 : 0.34;
    }
    if (this.level === IMMERSION_WEAK) {
      return this.isDark ? 0.16 : 0.10;
    }
    return this.isDark ? 0.34 : 0.20;
  }

  private secondaryGlowOpacity(): number {
    if (this.level === IMMERSION_STRONG) {
      return this.isDark ? 0.44 : 0.24;
    }
    if (this.level === IMMERSION_WEAK) {
      return this.isDark ? 0.10 : 0.06;
    }
    return this.isDark ? 0.24 : 0.14;
  }

  private topGradientHeight(): string {
    if (this.previewMode) {
      return '100%';
    }
    if (this.level === IMMERSION_STRONG) {
      return '44%';
    }
    if (this.level === IMMERSION_WEAK) {
      return '26%';
    }
    return '34%';
  }

  @Builder
  private renderParticles(emitRate: number, radius: number, maxAlpha: number) {
    Particle({
      particles: [
        {
          emitter: {
            particle: {
              type: ParticleType.POINT,
              config: {
                radius: radius
              },
              count: -1,
              lifetime: 5200,
              lifetimeRange: 1800
            },
            emitRate: emitRate,
            position: [0, 0],
            size: ['100%', '100%'],
            shape: ParticleEmitterShape.RECTANGLE
          },
          color: {
            range: this.isDark
              ? ['#60A5FA', '#E0F2FE']
              : ['#2078F0', '#93C5FD']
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
                  endMillis: 1400,
                  curve: Curve.EaseIn
                },
                {
                  from: maxAlpha,
                  to: 0.0,
                  startMillis: 3400,
                  endMillis: 5200,
                  curve: Curve.EaseOut
                }
              ]
            }
          },
          scale: {
            range: [0.45, 1.35],
            updater: {
              type: ParticleUpdater.RANDOM,
              config: [0.4, 1.45]
            }
          },
          velocity: {
            speed: [8, 26],
            angle: [-112, -68]
          }
        }
      ]
    })
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.None)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 1. 顶部主沉浸光感柔光层（同济蓝径向漫反射）
      Column()
        .width('100%')
        .height(this.topGradientHeight())
        .radialGradient({
          center: ['20%', '0%'],
          radius: this.previewMode ? '95%' : '82%',
          colors: this.isDark
            ? [['#2F84FF', 0.0], ['#0B4EA2', 0.45], ['#000B4EA2', 1.0]]
            : [['#3B8BFF', 0.0], ['#93C5FD', 0.48], ['#00EFF4FB', 1.0]]
        })
        .opacity(this.primaryGlowOpacity())
        .animation({ duration: 320, curve: Curve.EaseOut })
        .hitTestBehavior(HitTestMode.None)

      // 2. 右上角副光晕层（形成柔和双光感层次）
      Column()
        .width('100%')
        .height(this.topGradientHeight())
        .radialGradient({
          center: ['86%', '8%'],
          radius: this.previewMode ? '85%' : '68%',
          colors: this.isDark
            ? [['#38BDF8', 0.0], ['#1D4ED8', 0.45], ['#001D4ED8', 1.0]]
            : [['#60A5FA', 0.0], ['#BFDBFE', 0.50], ['#00EFF4FB', 1.0]]
        })
        .opacity(this.secondaryGlowOpacity())
        .animation({ duration: 320, curve: Curve.EaseOut })
        .hitTestBehavior(HitTestMode.None)

      // 3. 鸿蒙原生 GPU 粒子特效层（随强 / 均衡 / 弱三档自动切换密度与半径）
      if (this.particleEnabled) {
        if (this.level === IMMERSION_STRONG) {
          this.renderParticles(
            this.previewMode ? 12 : 8,
            this.previewMode ? 3.8 : 3.4,
            this.isDark ? 0.86 : 0.68
          )
        } else if (this.level === IMMERSION_WEAK) {
          this.renderParticles(
            this.previewMode ? 3 : 2,
            this.previewMode ? 2.4 : 2.2,
            this.isDark ? 0.42 : 0.30
          )
        } else {
          this.renderParticles(
            this.previewMode ? 7 : 5,
            this.previewMode ? 3.1 : 2.8,
            this.isDark ? 0.65 : 0.48
          )
        }
      }
    }
    .width('100%')
    .height('100%')
    .clip(true)
    .hitTestBehavior(HitTestMode.None)
  }
}
