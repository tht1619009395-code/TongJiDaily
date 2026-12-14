import BackgroundImage from '../utils/BgImageManager';

/**
 * 子页面（NavDestination）专属全屏壁纸底层。
 * 直接复用内存预解码的共享 PixelMap + syncLoad(true)，实现 0ms 首帧直出、零白屏延迟与 120fps 切页流畅度，
 * 并以 100% 不透明底色彻底隔离下层首页/设置页/TabBar。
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

        Image(BackgroundImage.displayPic)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .syncLoad(BackgroundImage.picPixelMap !== undefined)
          .interpolation(ImageInterpolation.Low)
          .draggable(false)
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
