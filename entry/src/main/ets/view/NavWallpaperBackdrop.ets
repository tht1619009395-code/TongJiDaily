import { display } from '@kit.ArkUI';
import BackgroundImage from '../utils/BgImageManager';

/**
 * 子页面（NavDestination）专属全屏壁纸底层。
 * - 使用内存预解码共享 PixelMap + syncLoad(true)，实现 0ms 首帧直出与 120fps 切页；
 * - 显式按真实屏幕高度从顶部 (0, 0) 铺满至屏幕最底端，彻底消除「考试信息」「本地课表」等
 *   高标题栏 NavDestination 页面底部出现与标题栏等高白条的问题。
 */
@Component
export struct NavWallpaperLayer {
  @State fullHeightVp: number = 0;

  private updateFullScreenHeight(): void {
    try {
      const disp = display.getDefaultDisplaySync();
      const hVp = this.getUIContext().px2vp(disp.height);
      if (hVp > 0) {
        this.fullHeightVp = Math.ceil(hVp) + 4;
      }
    } catch (_e) {
      // fallback to 100%
    }
  }

  aboutToAppear(): void {
    this.updateFullScreenHeight();
  }

  build() {
    if (BackgroundImage.showImage) {
      Stack({ alignContent: Alignment.TopStart }) {
        Column()
          .width('100%')
          .height(this.fullHeightVp > 0 ? this.fullHeightVp : '100%')
          .position({ x: 0, y: 0 })
          .backgroundColor($r('app.color.pure_white_or_black'))
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Image(BackgroundImage.displayPic)
          .width('100%')
          .height(this.fullHeightVp > 0 ? this.fullHeightVp : '100%')
          .position({ x: 0, y: 0 })
          .objectFit(ImageFit.Cover)
          .syncLoad(BackgroundImage.picPixelMap !== undefined)
          .interpolation(ImageInterpolation.Low)
          .draggable(false)
          .opacity(BackgroundImage.effectiveBrightness)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      }
      .width('100%')
      .height('100%')
      .clip(false)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .onAreaChange(() => {
        this.updateFullScreenHeight();
      })
      .hitTestBehavior(HitTestMode.None)
    }
  }
}

@Builder
export function NavWallpaperBackdrop() {
  NavWallpaperLayer()
}
