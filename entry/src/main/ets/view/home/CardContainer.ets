import BackgroundImage from '../../utils/BgImageManager'

/**
 * 现代卡片外壳：22vp 圆角 + 极细层次描边 + 浅色模式柔和投影，
 * 保持全应用视觉统一、边界清晰、深浅色自适应。
 */
@Component
export struct CardContainer {
  @BuilderParam content: () => void = this.emptyContent;

  @Builder
  emptyContent() {
  }

  build() {
    Column() {
      this.content()
    }
    .width('100%')
    .borderRadius(22)
    .clip(true)
    .backgroundColor(BackgroundImage.cardBgColor)
    .border({
      width: 0.6,
      color: BackgroundImage.darkMode ? '#1FFFFFFF' : '#100B4EA2'
    })
    .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)
  }
}
