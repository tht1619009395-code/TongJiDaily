
@Component
export default struct UpdateInfo {
  build() {
    List({ space: 8 }) {
      Repeat<string>(['v1_1_4', 'v1_1_3', 'v1_1_2', 'v1_1_1', 'v1_1_0', 'v1_0_31', 'v1_0_30', 'v1_0_29', 'v1_0_28', 'v1_0_27', 'v1_0_26', 'v1_0_25', 'v1_0_24', 'v1_0_23', 'v1_0_22', 'v1_0_21', 'v1_0_20', 'v1_0_19', 'v1_0_18', 'v1_0_17', 'v1_0_16', 'v1_0_15', 'v1_0_14', 'v1_0_13', 'v1_0_12', 'v1_0_11', 'v1_0_10', 'v1_0_9', 'v1_0_8', 'v1_0_7', 'v1_0_6', 'v1_0_5', 'v1_0_4', 'v3', 'v2', 'v1'])
        .each((ver: RepeatItem<string>) => {
          ListItem() {
            Column() {
              Text($r('app.string.version_' + ver.item + '_date'))
                .fontWeight(FontWeight.Bolder)
              Text($r('app.string.version_' + ver.item + '_extra'))
                .fontColor($r('app.color.red'))
              Row() {
                Text($r('app.string.feat'))
                  .fontWeight(FontWeight.Bold)
                  .fontSize(14)
                  .fontColor($r('app.color.pink'))
                  .margin({ right: 5 })
                Divider()
                  .layoutWeight(1)
              }
              .margin({ top: 5 })

              Text($r('app.string.version_' + ver.item + '_feat'))

              Row() {
                Text($r('app.string.fix'))
                  .fontWeight(FontWeight.Bold)
                  .fontSize(14)
                  .fontColor($r('app.color.bright_blue'))
                  .margin({ right: 5 })
                Divider()
                  .layoutWeight(1)
              }
              .margin({ top: 5 })

              Text($r('app.string.version_' + ver.item + '_fix'))
            }
            .alignItems(HorizontalAlign.Start)
            .margin({ left: 16, right: 16 })
            .padding(16)
            .borderRadius(20)
            .backgroundColor($r('app.color.grid_background'))
          }
          .width('100%')
        })
    }
    .width('100%')
  }
}