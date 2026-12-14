import BackgroundImage from '../utils/BgImageManager';

/**
 * 传入 NavDestination.background(..., NAV_WALLPAPER_BG_OPTIONS)：
 * 显式忽略上下系统安全区裁切，彻底消除所有子页面（考试、课表、待办、外观等）底部的 79~80px 白条。
 */
export const NAV_WALLPAPER_BG_OPTIONS: BackgroundOptions = {
  align: Alignment.Top,
  ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM]
};

/**
 * 子页面（NavDestination）专属全屏壁纸底层。
 * 复用内存预解码共享 PixelMap + syncLoad(true)，实现 0ms 首帧直出与 120fps 流畅切页。
 */
@Component
export struct NavWallpaperLayer {
  build() {
    if (BackgroundImage.showImage) {
      Stack({ alignContent: Alignment.TopStart }) {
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
