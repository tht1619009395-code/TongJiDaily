import { AbilityConstant, Configuration, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import AppState from '../core/store/AppState';
import { pushWidgetsUpdate } from '../core/system/FormBridge';

/**
 * 同济绳网 V2.0.0 主 UIAbility（100% 自研）
 * - 初始化本地 V2 存储与 AssetStoreKit 硬件加密库
 * - 处理桌面快捷方式与服务卡片深链路由
 * - 响应系统深浅色切换并实时推送服务卡片刷新
 */
export default class EntryAbility extends UIAbility {
  private pendingRoute: string = '';

  private extractRoute(want: Want): string {
    const params = want.parameters;
    if (!params) {
      return '';
    }
    const raw = params['router'] ?? params['route'] ?? '';
    return typeof raw === 'string' ? raw.trim() : '';
  }

  onCreate(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    AppState.init(this.context);
    AppState.syncSystemDarkMode(this.context.config.colorMode);
    this.pendingRoute = this.extractRoute(want);
  }

  onNewWant(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    AppState.refreshClock();
    const route = this.extractRoute(want);
    if (route !== '') {
      this.context.eventHub.emit('interknot_nav', route);
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    try {
      AppState.bindWindow(windowStage.getMainWindowSync());
    } catch (_e) { /* ignore */ }
    windowStage.loadContent('ui/pages/MainPage', (err) => {
      if (err && err.code) {
        console.error(`EntryAbility: loadContent failed: ${JSON.stringify(err)}`);
        return;
      }
      AppState.refreshInsetsNow();
      AppState.syncSystemBarColors();
      if (this.pendingRoute !== '') {
        const target = this.pendingRoute;
        this.pendingRoute = '';
        setTimeout(() => {
          this.context.eventHub.emit('interknot_nav', target);
        }, 120);
      }
    });
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    AppState.syncSystemDarkMode(newConfig.colorMode);
  }

  onForeground(): void {
    AppState.refreshClock();
    pushWidgetsUpdate();
  }

  onBackground(): void {
    pushWidgetsUpdate();
  }
}
