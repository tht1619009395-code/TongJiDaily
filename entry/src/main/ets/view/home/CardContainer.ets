import BackgroundImage from '../../utils/BgImageManager'

/**
 * 首页卡片外壳：自适应高度 + 液态毛玻璃半透明背景与玻璃高光边框。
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
    .borderRadius(20)
    .clip(true)
    .backgroundColor(BackgroundImage.cardBgColor)
    .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
    .border({
      width: BackgroundImage.cardBorderWidth,
      color: BackgroundImage.cardBorderColor
    })
  }
}
