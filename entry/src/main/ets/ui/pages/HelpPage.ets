import { APP_VERSION_TAG } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { GlassIconButton, ImmersiveTopBar, SectionTitleBar } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

interface HelpEntry {
  symbol: Resource;
  q: string;
  a: string;
  actionLabel?: string;
  actionRoute?: string;
}

const HELP_ITEMS: HelpEntry[] = [
  {
    symbol: $r('sys.symbol.calendar'),
    q: '如何导入同济 1 系统课表与考试？',
    a: '进入「同济课表」点击右上角「导入」（或进入「考试倒计时」点击「1系统导入」），登录后进入「我的课表 / 我的考试」页面，再点底部蓝色提取按钮即可一键解析 11 节次与教学周；也可直接点击课表空白格手动录入。',
    actionLabel: '前往同济课表',
    actionRoute: 'Schedule'
  },
  {
    symbol: $r('sys.symbol.qrcode'),
    q: 'Canvas 批量签到如何添加账号？安全吗？',
    a: '支持 3 种方式：① 点「网页登录抓取」登录后一键捕获 _canvas_middle_session；② 粘贴 BatchTJ JSON 批量导入；③ 手动粘贴单条 Cookie。所有令牌通过 HarmonyOS AssetStoreKit 硬件安全库加密保存，每个账号独立无状态会话直连 Canvas。',
    actionLabel: '管理签到账号',
    actionRoute: 'CanvasAccounts'
  },
  {
    symbol: $r('sys.symbol.star'),
    q: '负一屏和桌面服务卡片怎么配置效果最好？',
    a: '进入「服务卡片与负一屏」，推荐在华为负一屏添加 4×4 规格「今明课程」，可左右双栏同屏展示今日与明日全部课程；2×2 与 2×4 支持在卡片内点击切换今/明或手动刷新。',
    actionLabel: '配置服务卡片',
    actionRoute: 'Widgets'
  },
  {
    symbol: $r('sys.symbol.phone'),
    q: '「我的手机 · 极客遥测」都能查什么？',
    a: '基于 HarmonyOS API 26+ 原生底层接口，可实时监测电池充放电功率（W）/ 电流（mA）/ 电压 / 温度、温控等级、内核版本、累计开机次数、屏幕实时 SDR 亮度与 HDR 净空、支持刷新率档位、摄像头模组与全部板载传感器。',
    actionLabel: '查看极客遥测',
    actionRoute: 'MyPhone'
  },
  {
    symbol: $r('sys.symbol.lock'),
    q: '统一身份认证密码与本地备份安全吗？',
    a: '统一身份认证凭据仅加密存放在本机 HarmonyOS AssetStoreKit 硬件安全区，仅用于内置校园网页自动填入；设置页导出的 JSON 备份文件自动剔除全部密码与令牌，绝不外泄。'
  }
];

@Builder
export function HelpPageBuilder() {
  HelpPage()
}

@ComponentV2
export struct HelpPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local expandedIdx: number = 0;

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        AtmosphereBackdrop()

        Column() {
          ImmersiveTopBar({
            title: '使用帮助',
            onBack: () => { this.pathStack.pop(); }
          })

          Scroll() {
          Column({ space: 12 }) {
            LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
              Column({ space: 10 }) {
                SectionTitleBar({ title: '常见问题与操作指南', badge: APP_VERSION_TAG, symbol: $r('sys.symbol.questionmark_circle') })

                ForEach(HELP_ITEMS, (item: HelpEntry, idx: number) => {
                  Column({ space: 8 }) {
                    Row({ space: 10 }) {
                      Column() {
                        SymbolGlyph(item.symbol).fontSize(16).fontColor([$r('app.color.accent')])
                      }
                      .width(32)
                      .height(32)
                      .borderRadius(10)
                      .backgroundColor($r('app.color.accent_soft'))
                      .justifyContent(FlexAlign.Center)

                      Text(item.q)
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.text_primary'))
                        .layoutWeight(1)

                      SymbolGlyph(this.expandedIdx === idx ? $r('sys.symbol.chevron_left') : $r('sys.symbol.chevron_right'))
                        .fontSize(14)
                        .fontColor([$r('app.color.text_secondary')])
                        .rotate({ angle: this.expandedIdx === idx ? -90 : 0 })
                    }
                    .width('100%')
                    .onClick(() => {
                      this.expandedIdx = this.expandedIdx === idx ? -1 : idx;
                    })

                    if (this.expandedIdx === idx) {
                      Text(item.a)
                        .fontSize(12.5)
                        .fontColor($r('app.color.text_secondary'))
                        .lineHeight(19)
                        .width('100%')

                      if (item.actionLabel && item.actionRoute) {
                        Row() {
                          GlassIconButton({
                            symbol: $r('sys.symbol.chevron_right'),
                            label: item.actionLabel,
                            btnHeight: 32,
                            onTap: () => {
                              if (item.actionRoute) {
                                this.pathStack.pushPath({ name: item.actionRoute });
                              }
                            }
                          })
                        }
                        .width('100%')
                      }
                    }
                  }
                  .width('100%')
                  .padding(13)
                  .borderRadius(15)
                  .backgroundColor(AppState.isDark ? '#2B1A263C' : '#94FFFFFF')
                }, (item: HelpEntry, idx: number) => `hp_${idx}_${this.expandedIdx === idx}`)
              }
              .width('100%')
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: AppState.bottomInsetVp + 28 })
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(Color.Transparent)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}
