import { deviceInfo } from '@kit.BasicServicesKit';
import { HdsTabs, HdsTabsController } from '@kit.UIDesignKit';
import AppState from '../../core/store/AppState';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { HomeTab } from '../tabs/HomeTab';
import { WorkbenchTab } from '../tabs/WorkbenchTab';
import { SettingsTab } from '../tabs/SettingsTab';

/**
 * 同济绳网 V2.0.0 根导航壳（100% 自研 ArkUI V2 + HdsTabs 悬浮毛玻璃胶囊）
 * 在 API 20+ 原生启用 HdsTabs 悬浮毛玻璃胶囊，在 API 18–19 自动平滑降级至标准 Tabs。
 */
@Entry
@ComponentV2
struct MainPage {
  private pathStack: NavPathStack = new NavPathStack();
  private hdsTabsController: HdsTabsController | null =
    deviceInfo.sdkApiVersion >= 20 ? new HdsTabsController() : null;
  private fallbackTabsController: TabsController = new TabsController();
  @Local currentTab: number = 0;
  private minuteTimer: number = -1;
  private navListener: ((route: string) => void) | null = null;

  aboutToAppear(): void {
    const ctx = AppState.getHostContext();
    if (ctx !== null) {
      this.navListener = (route: string): void => {
        if (route !== '') {
          this.pathStack.pushPath({ name: route });
        }
      };
      ctx.eventHub.on('interknot_nav', this.navListener);
    }
    this.minuteTimer = setInterval(() => {
      AppState.refreshClock();
    }, 60000);
  }

  aboutToDisappear(): void {
    if (this.minuteTimer !== -1) {
      clearInterval(this.minuteTimer);
      this.minuteTimer = -1;
    }
    const ctx = AppState.getHostContext();
    if (ctx !== null && this.navListener !== null) {
      ctx.eventHub.off('interknot_nav', this.navListener);
      this.navListener = null;
    }
  }

  onPageShow(): void {
    AppState.refreshClock();
  }

  @Builder
  tabBarItem(label: string, idx: number, selectedIcon: Resource, normalIcon: Resource) {
    Column({ space: 2 }) {
      Image(this.currentTab === idx ? selectedIcon : normalIcon)
        .width(28)
        .height(28)
        .objectFit(ImageFit.Contain)
        .draggable(false)
      Text(label)
        .fontSize(10.5)
        .fontWeight(this.currentTab === idx ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.currentTab === idx ? $r('app.color.accent') : $r('app.color.text_secondary'))
    }
    .width('100%')
    .height(54)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.currentTab = idx;
      if (this.hdsTabsController !== null) {
        this.hdsTabsController.changeIndex(idx);
      } else {
        this.fallbackTabsController.changeIndex(idx);
      }
    })
  }

  build() {
    Navigation(this.pathStack) {
      Stack({ alignContent: Alignment.Top }) {
        AtmosphereBackdrop()

        if (deviceInfo.sdkApiVersion >= 23 && this.hdsTabsController !== null) {
          HdsTabs({ barPosition: BarPosition.End, controller: this.hdsTabsController }) {
            TabContent() {
              HomeTab({ pathStack: this.pathStack })
            }
            .tabBar(this.tabBarItem('首页', 0, $r('app.media.tab0_selected'), $r('app.media.tab0_unselected')))

            TabContent() {
              WorkbenchTab({ pathStack: this.pathStack })
            }
            .tabBar(this.tabBarItem('工作台', 1, $r('app.media.tab1_selected'), $r('app.media.tab1_unselected')))

            TabContent() {
              SettingsTab({ pathStack: this.pathStack })
            }
            .tabBar(this.tabBarItem('设置', 2, $r('app.media.tab2_selected'), $r('app.media.tab2_unselected')))
          }
          .vertical(false)
          .barOverlap(true)
          .barFloatingStyle({
            barBottomMargin: 18
          })
          .animationDuration(240)
          .onChange((idx: number) => {
            this.currentTab = idx;
          })
          .width('100%')
          .height('100%')
        } else {
          Tabs({ barPosition: BarPosition.End, controller: this.fallbackTabsController }) {
            TabContent() {
              HomeTab({ pathStack: this.pathStack })
            }
            .tabBar(this.tabBarItem('首页', 0, $r('app.media.tab0_selected'), $r('app.media.tab0_unselected')))

            TabContent() {
              WorkbenchTab({ pathStack: this.pathStack })
            }
            .tabBar(this.tabBarItem('工作台', 1, $r('app.media.tab1_selected'), $r('app.media.tab1_unselected')))

            TabContent() {
              SettingsTab({ pathStack: this.pathStack })
            }
            .tabBar(this.tabBarItem('设置', 2, $r('app.media.tab2_selected'), $r('app.media.tab2_unselected')))
          }
          .vertical(false)
          .barOverlap(true)
          .barBackgroundColor($r('app.color.card_bg'))
          .animationDuration(240)
          .onChange((idx: number) => {
            this.currentTab = idx;
          })
          .width('100%')
          .height('100%')
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
    .hideTitleBar(true)
    .mode(NavigationMode.Auto)
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
  }
}
