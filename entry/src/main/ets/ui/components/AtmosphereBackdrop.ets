import AppState from '../../core/store/AppState';

/**
 * HarmonyOS NEXT 原生三档沉浸光感 + Particle 星光微粒背景（100% 自研 ArkUI V2）
 */
@ComponentV2
export struct AtmosphereBackdrop {
  private topGlowColor(): string {
    const lv = AppState.settings.immersionLevel;
    if (AppState.isDark) {
      if (lv === 0) {
        return '#1A3B82F6';
      }
      if (lv === 2) {
        return '#4860A5FA';
      }
      return '#2E60A5FA';
    }
    if (lv === 0) {
      return '#140B4EA2';
    }
    if (lv === 2) {
      return '#360B4EA2';
    }
    return '#220B4EA2';
  }

  private emitRate(): number {
    const lv = AppState.settings.immersionLevel;
    if (lv === 0) {
      return 1;
    }
    if (lv === 2) {
      return 4;
    }
    return 2;
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Column()
        .width('100%')
        .height(250)
        .linearGradient({
          angle: 180,
          colors: [
            [this.topGlowColor(), 0.0],
            ['#00000000', 1.0]
          ]
        })
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])

      if (AppState.settings.particlesEnabled) {
        Particle({
          particles: [
            {
              emitter: {
                particle: {
                  type: ParticleType.IMAGE,
                  config: {
                    src: $r('app.media.particle_star'),
                    size: [10, 10]
                  },
                  count: 14,
                  lifetime: 4600,
                  lifetimeRange: 1400
                },
                emitRate: this.emitRate(),
                position: ['0%', '0%'],
                size: ['100%', '26%'],
                shape: ParticleEmitterShape.RECTANGLE
              },
              opacity: {
                range: [0.18, AppState.isDark ? 0.65 : 0.45],
                updater: {
                  type: ParticleUpdater.CURVE,
                  config: [
                    { from: 0.0, to: 0.6, startMillis: 0, endMillis: 1200, curve: Curve.EaseIn },
                    { from: 0.6, to: 0.0, startMillis: 2600, endMillis: 4600, curve: Curve.EaseOut }
                  ]
                }
              },
              scale: {
                range: [0.6, 1.25]
              },
              velocity: {
                speed: [3, 9],
                angle: [60, 120]
              }
            }
          ]
        })
          .width('100%')
          .height(220)
          .hitTestBehavior(HitTestMode.None)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.None)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
