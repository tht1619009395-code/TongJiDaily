import { uiMaterial } from '@kit.ArkUI';
import AppState from '../../core/store/AppState';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { buildLiquidMaterial, glassFallbackEffect, glassShadowOptions } from '../components/LiquidGlass';
import { WelcomeUpdateSheet } from '../components/WelcomeUpdateSheet';
import { HomeTab } from '../tabs/HomeTab';
import { WorkbenchTab } from '../tabs/WorkbenchTab';
import { SettingsTab } from '../tabs/SettingsTab';

/**
 * 同济绳网 V2.0.3 根导航壳（HarmonyOS API 26+ 绝对居中 Apple 级液态玻璃悬浮胶囊 + 更新欢迎说明）
 */
@Entry
@ComponentV2
struct MainPage {
  private pathStack: NavPathStack = new NavPathStack();
  private tabsController: TabsController = new TabsController();
  @Local currentTab: number = 0;
  @Local showWelcomeSheet: boolean = false;
  private minuteTimer: number = -1;
  private welcomeTimer: number = -1;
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

    if (AppState.hasUnseenUpdate()) {
      this.welcomeTimer = setTimeout(() => {
        this.showWelcomeSheet = true;
      }, 220);
    }
  }

  aboutToDisappear(): void {
    if (this.minuteTimer !== -1) {
      clearInterval(this.minuteTimer);
      this.minuteTimer = -1;
    }
    if (this.welcomeTimer !== -1) {
      clearTimeout(this.welcomeTimer);
      this.welcomeTimer = -1;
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

  private useImmersive(): boolean {
    try {
      return uiMaterial.isImmersiveMaterialSupported();
    } catch (_e) {
      return false;
    }
  }

  @Builder
  welcomeSheetBuilder() {
    WelcomeUpdateSheet({
      onDismiss: () => {
        AppState.markCurrentVersionSeen();
        this.showWelcomeSheet = false;
      }
    })
  }

  @Builder
  dockTabItem(label: string, idx: number, selectedIcon: Resource, normalIcon: Resource) {
    Stack({ alignContent: Alignment.Center }) {
      // 选中态 Apple 级液态玻璃镜面透镜泡（与外胶囊四边等距 5vp 完全居中）
      if (this.currentTab === idx) {
        Column()
          .width('100%')
          .height('100%')
          .borderRadius(25)
          .backgroundColor(AppState.isDark ? '#2E60A5FA' : '#7AFFFFFF')
          .linearGradient({
            angle: 180,
            colors: AppState.isDark
              ? [['#4293C5FD', 0.0], ['#182563EB', 1.0]]
              : [['#B8FFFFFF', 0.0], ['#4DDCEEFF', 1.0]]
          })
          .border({
            width: { top: 1.0, left: 0.8, right: 0.8, bottom: 0.5 },
            color: {
              top: AppState.isDark ? '#78BFDBFE' : '#FFFFFFFF',
              left: AppState.isDark ? '#4560A5FA' : '#C8FFFFFF',
              right: AppState.isDark ? '#4560A5FA' : '#C8FFFFFF',
              bottom: AppState.isDark ? '#243B82F6' : '#70FFFFFF'
            }
          })
          .shadow({
            radius: 12,
            color: AppState.isDark ? '#33000000' : '#140B4EA2',
            offsetY: 3
          })
      }

      Column({ space: 2 }) {
        Image(this.currentTab === idx ? selectedIcon : normalIcon)
          .width(24)
          .height(24)
          .objectFit(ImageFit.Contain)
          .draggable(false)
        Text(label)
          .fontSize(10.5)
          .fontWeight(this.currentTab === idx ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.currentTab === idx ? $r('app.color.accent') : $r('app.color.text_secondary'))
          .maxLines(1)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    }
    .layoutWeight(1)
    .height('100%')
    .onClick(() => {
      if (this.currentTab !== idx) {
        this.currentTab = idx;
        this.tabsController.changeIndex(idx);
      }
    })
  }

  build() {
    Navigation(this.pathStack) {
      Stack({ alignContent: Alignment.Bottom }) {
        AtmosphereBackdrop()

        // 主内容区（支持左右平滑滑动切换 Tab，隐藏默认底栏）
        Tabs({ barPosition: BarPosition.End, controller: this.tabsController }) {
          TabContent() {
            HomeTab({ pathStack: this.pathStack })
          }
          TabContent() {
            WorkbenchTab({ pathStack: this.pathStack })
          }
          TabContent() {
            SettingsTab({ pathStack: this.pathStack })
          }
        }
        .barHeight(0)
        .scrollable(true)
        .animationDuration(260)
        .onChange((idx: number) => {
          this.currentTab = idx;
        })
        .width('100%')
        .height('100%')

        // 底部绝对居中 Apple 级液态玻璃悬浮胶囊 Dock
        Row() {
          Row({ space: 4 }) {
            this.dockTabItem('首页', 0, $r('app.media.tab0_selected'), $r('app.media.tab0_unselected'))
            this.dockTabItem('工作台', 1, $r('app.media.tab1_selected'), $r('app.media.tab1_unselected'))
            this.dockTabItem('设置', 2, $r('app.media.tab2_selected'), $r('app.media.tab2_unselected'))
          }
          .width('100%')
          .height('100%')
          .padding(5)
          .borderRadius(31)
          .linearGradient({
            angle: 180,
            colors: AppState.isDark
              ? [['#24B8DAFF', 0.0], ['#00FFFFFF', 0.42]]
              : [['#66FFFFFF', 0.0], ['#00FFFFFF', 0.42]]
          })
          .border({
            width: { top: 1.2, left: 0.9, right: 0.9, bottom: 0.7 },
            color: {
              top: AppState.isDark ? '#66B8DBFF' : '#F5FFFFFF',
              left: AppState.isDark ? '#3888B8F0' : '#B8FFFFFF',
              right: AppState.isDark ? '#3888B8F0' : '#B8FFFFFF',
              bottom: AppState.isDark ? '#246090CC' : '#78FFFFFF'
            }
          })
        }
        .width(288)
        .height(62)
        .borderRadius(31)
        .clip(true)
        .backgroundEffect(glassFallbackEffect(AppState.isDark, 'pill'))
        .systemMaterial(
          this.useImmersive()
            ? buildLiquidMaterial(AppState.isDark, 'pill', true)
            : undefined
        )
        .shadow(glassShadowOptions(AppState.isDark, 'pill'))
        .margin({ bottom: Math.max(12, AppState.bottomInsetVp) + 6 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Transparent)
    }
    .hideTitleBar(true)
    .mode(NavigationMode.Auto)
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
    .bindSheet($$this.showWelcomeSheet, this.welcomeSheetBuilder(), {
      height: SheetSize.FIT_CONTENT,
      dragBar: true,
      showClose: false,
      blurStyle: BlurStyle.COMPONENT_ULTRA_THICK,
      backgroundColor: AppState.isDark ? '#E6141C2B' : '#E0F5F9FF',
      onDisappear: () => {
        AppState.markCurrentVersionSeen();
      }
    })
  }
}
