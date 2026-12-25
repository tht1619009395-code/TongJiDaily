import { common } from '@kit.AbilityKit';
import AppState from '../../core/store/AppState';
import HuaweiCloudSync from '../../core/system/HuaweiCloudSync';
import { AtmosphereBackdrop } from '../components/AtmosphereBackdrop';
import { ImmersiveTopBar, SectionTitleBar } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

@Builder
export function HuaweiCloudPageBuilder() {
  HuaweiCloudPage()
}

@ComponentV2
export struct HuaweiCloudPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local vaultPassphrase: string = '';
  @Local statusBanner: string = '';
  @Local statusIsError: boolean = false;
  @Local busy: boolean = false;

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
    } catch (_e) { /* ignore */ }
  }

  private formatSyncTime(ms: number): string {
    if (ms <= 0) {
      return '尚未同步';
    }
    const d = new Date(ms);
    const mo = String(d.getMonth() + 1).padStart(2, '0');
    const da = String(d.getDate()).padStart(2, '0');
    const hh = String(d.getHours()).padStart(2, '0');
    const mm = String(d.getMinutes()).padStart(2, '0');
    return `${d.getFullYear()}-${mo}-${da} ${hh}:${mm}`;
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        AtmosphereBackdrop()

        Column() {
          ImmersiveTopBar({
            title: '华为账号与云同步',
            onBack: () => { this.pathStack.pop(); }
          })

          Scroll() {
            Column({ space: 14 }) {
              // 顶部英雄总览卡
              LiquidGlassCard({ cardRadius: 24, cardPadding: 18, variant: 'hero' }) {
                Column({ space: 8 }) {
                  Row({ space: 10 }) {
                    Column() {
                      SymbolGlyph($r('sys.symbol.cloud'))
                        .fontSize(24)
                        .fontColor([AppState.isDark ? '#60A5FA' : $r('app.color.accent')])
                    }
                    .width(44)
                    .height(44)
                    .borderRadius(14)
                    .backgroundColor(AppState.isDark ? '#20324E' : $r('app.color.card_bg'))
                    .justifyContent(FlexAlign.Center)

                    Column({ space: 3 }) {
                      Text('系统华为账号无缝复用')
                        .fontSize(17)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(Color.White)
                      Text(`上次同步：${this.formatSyncTime(AppState.settings.cloudLastSyncAt)}`)
                        .fontSize(12)
                        .fontColor('#E6FFFFFF')
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)
                  }
                  .width('100%')

                  Text(AppState.settings.cloudLastSyncMode !== ''
                    ? `通道：${AppState.settings.cloudLastSyncMode}`
                    : '直接复用本机系统已登录华为账号，通过 AssetStoreKit 云密钥链与华为云盘加密备份，换机重装零丢失。')
                    .fontSize(11.5)
                    .fontColor('#DCE8FF')
                    .lineHeight(17)
                    .width('100%')
                }
                .width('100%')
              }

              // 1. 华为账号云密钥链同步（AssetStoreKit TRUSTED_ACCOUNT）
              LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
                Column({ space: 10 }) {
                  SectionTitleBar({
                    title: '华为账号云密钥链同步',
                    badge: AppState.settings.cloudSyncEnabled ? '自动同步中' : '手动模式',
                    symbol: $r('sys.symbol.lock')
                  })

                  Text('基于 HarmonyOS AssetStoreKit（TRUSTED_ACCOUNT），自动将同济统一身份认证与全部 Canvas 签到账号加密同步至同一华为账号下的可信设备。')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .lineHeight(18)
                    .width('100%')

                  Row() {
                    Column({ space: 2 }) {
                      Text('变更时自动同步至华为云')
                        .fontSize(14)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_primary'))
                      Text(`当前已存：${AppState.studentId !== '' ? '同济账号 ' + AppState.studentId : '未存同济账号'} · ${AppState.canvasAccounts.length} 个 Canvas 账号`)
                        .fontSize(11)
                        .fontColor($r('app.color.text_secondary'))
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Toggle({ type: ToggleType.Switch, isOn: AppState.settings.cloudSyncEnabled })
                      .selectedColor($r('app.color.accent'))
                      .onChange((isOn: boolean) => {
                        AppState.updateSettings({ cloudSyncEnabled: isOn });
                        if (isOn) {
                          const res = HuaweiCloudSync.uploadToHuaweiCloud();
                          this.statusBanner = res.message;
                          this.statusIsError = !res.ok;
                          this.toast(res.message);
                        }
                      })
                  }
                  .width('100%')
                  .padding({ left: 12, right: 10, top: 10, bottom: 10 })
                  .borderRadius(13)
                  .backgroundColor($r('app.color.inner_bg'))

                  Row({ space: 10 }) {
                    Button('上传至华为云')
                      .layoutWeight(1)
                      .height(42)
                      .fontSize(13.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                      .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
                      .borderRadius(13)
                      .onClick(() => {
                        const res = HuaweiCloudSync.uploadToHuaweiCloud();
                        this.statusBanner = res.message;
                        this.statusIsError = !res.ok;
                        this.toast(res.message);
                      })

                    Button('从华为云恢复')
                      .layoutWeight(1)
                      .height(42)
                      .fontSize(13.5)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.accent'))
                      .backgroundColor($r('app.color.accent_soft'))
                      .borderRadius(13)
                      .onClick(() => {
                        const res = HuaweiCloudSync.restoreFromHuaweiCloud();
                        this.statusBanner = res.message;
                        this.statusIsError = !res.ok;
                        this.toast(res.message);
                      })
                  }
                  .width('100%')

                  if (this.statusBanner !== '') {
                    Text(this.statusBanner)
                      .fontSize(12)
                      .lineHeight(18)
                      .fontColor(this.statusIsError ? $r('app.color.danger') : $r('app.color.accent'))
                      .width('100%')
                      .padding(10)
                      .borderRadius(11)
                      .backgroundColor(this.statusIsError ? $r('app.color.danger_soft') : $r('app.color.accent_soft'))
                  }

                  Button('清除华为云端凭据记录')
                    .width('100%')
                    .height(38)
                    .fontSize(13)
                    .fontColor($r('app.color.danger'))
                    .backgroundColor($r('app.color.danger_soft'))
                    .borderRadius(12)
                    .onClick(() => {
                      HuaweiCloudSync.clearHuaweiCloudVault();
                      this.statusBanner = '已清除华为云密钥链中的同步记录';
                      this.statusIsError = false;
                      this.toast('已清除云端凭据');
                    })
                }
                .width('100%')
              }

              // 2. 华为云盘全量加密备份（.tjvault）
              LiquidGlassCard({ cardRadius: 22, cardPadding: 16 }) {
                Column({ space: 10 }) {
                  SectionTitleBar({
                    title: '华为云盘加密保险箱',
                    badge: '.tjvault · AES-128',
                    symbol: $r('sys.symbol.folder')
                  })

                  Text('将同济账号、全部 Canvas 凭据以及本地课表、考试、待办、绩点用你设定的口令做 AES-128-CBC 加密，存入系统「华为云盘」，换机或卸载重装后随时一键解密还原。')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .lineHeight(18)
                    .width('100%')

                  TextInput({ text: this.vaultPassphrase, placeholder: '输入加密 / 解密口令（至少 4 位）' })
                    .type(InputType.Password)
                    .onChange((v: string) => { this.vaultPassphrase = v; })

                  Row({ space: 10 }) {
                    Button(this.busy ? '处理中...' : '加密存至云盘')
                      .layoutWeight(1)
                      .height(42)
                      .fontSize(13.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                      .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
                      .borderRadius(13)
                      .enabled(!this.busy)
                      .onClick(async () => {
                        const ctx = AppState.getHostContext();
                        if (ctx === null) {
                          return;
                        }
                        this.busy = true;
                        const res = await HuaweiCloudSync.exportEncryptedVaultToCloudDrive(
                          ctx as common.UIAbilityContext,
                          this.vaultPassphrase
                        );
                        this.busy = false;
                        this.statusBanner = res.message;
                        this.statusIsError = !res.ok;
                        this.toast(res.message);
                      })

                    Button('从云盘解密恢复')
                      .layoutWeight(1)
                      .height(42)
                      .fontSize(13.5)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.accent'))
                      .backgroundColor($r('app.color.accent_soft'))
                      .borderRadius(13)
                      .enabled(!this.busy)
                      .onClick(async () => {
                        const ctx = AppState.getHostContext();
                        if (ctx === null) {
                          return;
                        }
                        this.busy = true;
                        const res = await HuaweiCloudSync.importEncryptedVaultFromCloudDrive(
                          ctx as common.UIAbilityContext,
                          this.vaultPassphrase
                        );
                        this.busy = false;
                        this.statusBanner = res.message;
                        this.statusIsError = !res.ok;
                        this.toast(res.message);
                      })
                  }
                  .width('100%')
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
