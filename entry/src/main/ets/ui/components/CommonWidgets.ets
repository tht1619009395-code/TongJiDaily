/**
 * 同济绳网 V2.0.0 公共自研 ArkUI V2 组件库（零第三方依赖）
 * 含原生手势缩放高清看图器（支持双指缩放、拖拽平移与双击复原）。
 */

@ComponentV2
export struct SectionTitleBar {
  @Param title: string = '';
  @Param badge: string = '';
  @Param showArrow: boolean = false;

  build() {
    Row({ space: 8 }) {
      Column()
        .width(3.5)
        .height(16)
        .borderRadius(2)
        .backgroundColor($r('app.color.accent'))

      Text(this.title)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)

      if (this.badge !== '') {
        Text(this.badge)
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent'))
          .backgroundColor($r('app.color.accent_soft'))
          .padding({ left: 9, right: 9, top: 3, bottom: 3 })
          .borderRadius(999)
          .maxLines(1)
      }

      if (this.showArrow) {
        Image($r('app.media.chevron_right'))
          .width(16)
          .height(16)
          .opacity(0.6)
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .margin({ bottom: 10 })
  }
}

@ComponentV2
export struct MascotEmptyView {
  @Param message: string = '';

  build() {
    Column({ space: 8 }) {
      Image($r('app.media.mascot_furina'))
        .height(88)
        .objectFit(ImageFit.Contain)
        .interpolation(ImageInterpolation.Medium)
      Text(this.message)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
        .lineHeight(19)
    }
    .width('100%')
    .padding({ top: 12, bottom: 12, left: 10, right: 10 })
    .alignItems(HorizontalAlign.Center)
  }
}

@ComponentV2
export struct SegmentedPill {
  @Param options: string[] = [];
  @Param selectedIndex: number = 0;
  @Event onSelect: (index: number) => void = () => {};

  build() {
    Row({ space: 3 }) {
      ForEach(this.options, (label: string, idx: number) => {
        Text(label)
          .fontSize(12.5)
          .fontWeight(this.selectedIndex === idx ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.selectedIndex === idx ? Color.White : $r('app.color.text_primary'))
          .textAlign(TextAlign.Center)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
          .padding({ top: 8, bottom: 8, left: 4, right: 4 })
          .borderRadius(11)
          .backgroundColor(this.selectedIndex === idx ? $r('app.color.accent') : Color.Transparent)
          .onClick(() => {
            this.onSelect(idx);
          })
      }, (label: string, idx: number) => `seg_${idx}_${label}`)
    }
    .width('100%')
    .padding(3)
    .borderRadius(14)
    .backgroundColor($r('app.color.inner_bg'))
    .border({ width: 0.7, color: $r('app.color.card_border') })
  }
}

/**
 * 100% 自研原生手势高清看图浮层（支持双指缩放、拖拽平移与双击复原）
 */
@ComponentV2
export struct NativeImageModal {
  @Param src: ResourceStr = '';
  @Event onClose: () => void = () => {};
  @Local imgScale: number = 1;
  @Local savedScale: number = 1;
  @Local offsetX: number = 0;
  @Local offsetY: number = 0;
  @Local savedX: number = 0;
  @Local savedY: number = 0;

  build() {
    Stack({ alignContent: Alignment.TopEnd }) {
      Column() {
        Image(this.src)
          .width('100%')
          .objectFit(ImageFit.Contain)
          .scale({ x: this.imgScale, y: this.imgScale })
          .translate({ x: this.offsetX, y: this.offsetY })
          .gesture(
            GestureGroup(GestureMode.Parallel,
              PinchGesture({ fingers: 2 })
                .onActionUpdate((event: GestureEvent) => {
                  this.imgScale = Math.max(1, Math.min(4, this.savedScale * event.scale));
                })
                .onActionEnd(() => {
                  this.savedScale = this.imgScale;
                  if (this.imgScale <= 1.02) {
                    this.imgScale = 1;
                    this.savedScale = 1;
                    this.offsetX = 0;
                    this.offsetY = 0;
                    this.savedX = 0;
                    this.savedY = 0;
                  }
                }),
              PanGesture()
                .onActionUpdate((event: GestureEvent) => {
                  if (this.imgScale > 1.05) {
                    this.offsetX = this.savedX + event.offsetX;
                    this.offsetY = this.savedY + event.offsetY;
                  }
                })
                .onActionEnd(() => {
                  this.savedX = this.offsetX;
                  this.savedY = this.offsetY;
                }),
              TapGesture({ count: 2 })
                .onAction(() => {
                  if (this.imgScale > 1.2) {
                    this.imgScale = 1;
                    this.savedScale = 1;
                    this.offsetX = 0;
                    this.offsetY = 0;
                    this.savedX = 0;
                    this.savedY = 0;
                  } else {
                    this.imgScale = 2.2;
                    this.savedScale = 2.2;
                  }
                })
            )
          )
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .backgroundColor('#EB000000')
      .onClick(() => {
        if (this.imgScale <= 1.05) {
          this.onClose();
        }
      })

      Button('关闭')
        .fontSize(13)
        .fontColor(Color.White)
        .backgroundColor('#55FFFFFF')
        .borderRadius(999)
        .margin({ top: 48, right: 16 })
        .onClick(() => {
          this.onClose();
        })
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
