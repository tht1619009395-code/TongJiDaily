import BackgroundImage from '../utils/BgImageManager';

/**
 * 子页面（NavDestination）专属全屏壁纸底层。
 * 使用 100% 不透明底色 + 全屏 Cover 壁纸，彻底隔离 Navigation 底层首页/设置页/TabBar，
 * 消除打开子页面及侧滑返回时的透视叠影、残影与毛玻璃串色问题。
 */
@Component
export struct NavWallpaperLayer {
  build() {
    if (BackgroundImage.showImage) {
      Stack() {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor($r('app.color.pure_white_or_black'))
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Image(BackgroundImage.pic)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .autoResize(true)
          .opacity(BackgroundImage.effectiveBrightness)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      }
      .width('100%')
      .height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .hitTestBehavior(HitTestMode.None)
    }
  }
}

@Builder
export function NavWallpaperBackdrop() {
  NavWallpaperLayer()
}
