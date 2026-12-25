import AppState from '../../core/store/AppState';

/**
 * Apple 级无缝流体星云环境光底景（纯数学径向渐变 radialGradient + 原生 Particle 星光）。
 * 浅色通透柔蓝、深色深邃曜石蓝（#0A0E17 基底 + 克制深海蓝极光），全屏无缝柔和过渡。
 */
@ComponentV2
export struct AtmosphereBackdrop {
  private strength(): number {
    const lv = AppState.settings.immersionLevel;
    if (lv === 0) {
      return 0.55;
    }
    if (lv === 2) {
      return 1.3;
    }
    return 1.0;
  }

  private alphaHex(baseAlpha: number): string {
    const val = Math.max(0, Math.min(255, Math.round(baseAlpha * this.strength())));
    return val.toString(16).padStart(2, '0');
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
    Stack({ alignContent: Alignment.TopStart }) {
      // 底层清透渐层基底（深色模式采用经典深邃曜石蓝 #0A0E17）
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 165,
          colors: AppState.isDark
            ? [['#0A0E17', 0.0], ['#0D1526', 0.5], ['#0A0E17', 1.0]]
            : [['#EBF2FD', 0.0], ['#F4F7FE', 0.5], ['#ECF3FC', 1.0]]
        })

      // 无缝径向光晕 1：左上同济深海蓝
      Column()
        .width('100%')
        .height('100%')
        .radialGradient({
          center: ['12%', '6%'],
          radius: '62%',
          colors: [
            [AppState.isDark ? `#${this.alphaHex(0x38)}1E40AF` : `#${this.alphaHex(0x46)}2B7AF0`, 0.0],
            ['#00000000', 1.0]
          ]
        })

      // 无缝径向光晕 2：右上冰青星云光晕
      Column()
        .width('100%')
        .height('100%')
        .radialGradient({
          center: ['88%', '16%'],
          radius: '58%',
          colors: [
            [AppState.isDark ? `#${this.alphaHex(0x28)}0C4A6E` : `#${this.alphaHex(0x44)}38BDF8`, 0.0],
            ['#00000000', 1.0]
          ]
        })

      // 无缝径向光晕 3：中右柔紫罗兰折射层
      Column()
        .width('100%')
        .height('100%')
        .radialGradient({
          center: ['82%', '48%'],
          radius: '56%',
          colors: [
            [AppState.isDark ? `#${this.alphaHex(0x22)}312E81` : `#${this.alphaHex(0x30)}818CF8`, 0.0],
            ['#00000000', 1.0]
          ]
        })

      // 无缝径向光晕 4：左下深蓝透光层（衬托底部悬浮液态玻璃胶囊）
      Column()
        .width('100%')
        .height('100%')
        .radialGradient({
          center: ['16%', '84%'],
          radius: '60%',
          colors: [
            [AppState.isDark ? `#${this.alphaHex(0x2E)}0F2A5F` : `#${this.alphaHex(0x40)}60A5FA`, 0.0],
            ['#00000000', 1.0]
          ]
        })

      // 顶部原生星光粒子层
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
                  count: 16,
                  lifetime: 4600,
                  lifetimeRange: 1400
                },
                emitRate: this.emitRate(),
                position: ['0%', '0%'],
                size: ['100%', '28%'],
                shape: ParticleEmitterShape.RECTANGLE
              },
              opacity: {
                range: [0.15, AppState.isDark ? 0.52 : 0.5],
                updater: {
                  type: ParticleUpdater.CURVE,
                  config: [
                    { from: 0.0, to: 0.55, startMillis: 0, endMillis: 1200, curve: Curve.EaseIn },
                    { from: 0.55, to: 0.0, startMillis: 2600, endMillis: 4600, curve: Curve.EaseOut }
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
          .height(240)
          .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.None)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
