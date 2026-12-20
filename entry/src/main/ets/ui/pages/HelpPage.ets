import { SectionTitleBar } from '../components/CommonWidgets';

interface HelpEntry {
  q: string;
  a: string;
}

const HELP_ITEMS: HelpEntry[] = [
  {
    q: '如何导入同济 1 系统课表？',
    a: '进入「同济课表」页，点击右上角「1系统导入」，登录后打开「我的课表」页面，再点击底部「提取本页课表」即可一键解析 11 节次与教学周；也可直接点击课表空白格手动录入或修改。'
  },
  {
    q: 'Canvas 批量签到如何使用？会泄露密码吗？',
    a: '在「Canvas 批量签到」中粘贴 BatchTJ JSON 或手动添加 _canvas_middle_session Cookie。所有令牌通过 HarmonyOS AssetStoreKit 硬件加密库保存在本机，签到时每个账号使用完全独立的无状态 HTTP 会话直连同济 Canvas，不经过任何第三方服务器。'
  },
  {
    q: '负一屏和桌面服务卡片如何显示今明两日课程？',
    a: '进入「设置 → 桌面与负一屏服务卡片」，推荐添加 4×4 规格到华为负一屏，即可同屏左右分栏显示今日与明日课程；2×2 与 2×4 支持直接在卡片上点击切换「今日/明日」或点右上角刷新。'
  },
  {
    q: '统一身份认证密码存在哪里？',
    a: '仅通过 HarmonyOS 原生 AssetStoreKit 加密存储在当前设备硬件安全区中，仅用于内置校园网页遇到 ids.tongji.edu.cn / iam.tongji.edu.cn 时自动填入，导出的本地 JSON 备份不包含任何密码。'
  },
  {
    q: 'V2.0.0 与旧版有什么架构区别？',
    a: 'V2.0.0 彻底移除了全部历史开源代码与第三方依赖，100% 基于 HarmonyOS NEXT ArkUI 状态管理 V2（@ComponentV2 / @ObservedV2 / @Trace）、HdsTabs 悬浮胶囊、AssetStoreKit、FormKit、ScanKit、CalendarKit 与自研手势看图器重构。'
  }
];

@Builder
export function HelpPageBuilder() {
  HelpPage()
}

@ComponentV2
export struct HelpPage {
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 12 }) {
          Column({ space: 10 }) {
            SectionTitleBar({ title: '常见问题与指南', badge: 'V2.0.0' })
            ForEach(HELP_ITEMS, (item: HelpEntry, idx: number) => {
              Column({ space: 6 }) {
                Text(`${idx + 1}. ${item.q}`)
                  .fontSize(14.5)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .width('100%')
                Text(item.a)
                  .fontSize(12.5)
                  .fontColor($r('app.color.text_secondary'))
                  .lineHeight(19)
                  .width('100%')
              }
              .width('100%')
              .padding(13)
              .borderRadius(14)
              .backgroundColor($r('app.color.inner_bg'))
            }, (item: HelpEntry, idx: number) => `hp_${idx}`)
          }
          .width('100%')
          .padding(16)
          .borderRadius(20)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 0.7, color: $r('app.color.card_border') })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 28 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
      .scrollBar(BarState.Off)
    }
    .title('使用帮助')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
