/**
 * 自定义壁纸功能已移除，保留空实现以兼容全部页面引用。
 */
export const NAV_WALLPAPER_BG_OPTIONS: BackgroundOptions = {
  align: Alignment.Top
};

@Component
export struct NavWallpaperLayer {
  build() {
  }
}

@Builder
export function NavWallpaperBackdrop() {
  NavWallpaperLayer()
}
