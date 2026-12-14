import { common } from '@kit.AbilityKit';
import { hostContext } from '../constants/BasicConstants';
import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import accountInfoProvider from '../utils/Encryption';
import canvasAccountStore from '../utils/canvas/CanvasAccountStore';
import { formatTimestamp } from '../utils/canvas/CanvasHistoryStore';
import huaweiCloudVault, { HuaweiCloudState } from '../utils/HuaweiCloudVault';

@Builder
export function HuaweiAccountBuilder(_name: string, _param?: Object) {
  HuaweiAccountPage();
}

@Component
struct HuaweiAccountPage {
  pathStack: NavPathStack = new NavPathStack();
  @State cloudState: HuaweiCloudState = huaweiCloudVault.getState();
  @State autoSyncEnabled: boolean = huaweiCloudVault.getState().cloudSyncEnabled;
  @State tongjiUid: string = accountInfoProvider.getUID();
  @State hasTongjiPwd: boolean = accountInfoProvider.hasCredentials();
  @State canvasCount: number = 0;
  @State courseCount: number = 0;
  @State statusBanner: string = '';
  @State statusIsError: boolean = false;
  @State hasCloudRecord: boolean = false;
  @State vaultPassphrase: string = '';

  private resolveAbilityContext(): common.UIAbilityContext {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (ctx !== undefined && ctx !== null) {
        return ctx;
      }
    } catch (_e) {
      // fallback to cached hostContext
    }
    return hostContext() as common.UIAbilityContext;
  }

  private readableAccent(): string {
    if (BackgroundImage.darkMode && BackgroundImage.themeColor === 0) {
      return '#5CA4FF';
    }
    return presetColor[BackgroundImage.themeColor].accentColor;
  }

  private primaryButtonBg(): string {
    if (BackgroundImage.darkMode && BackgroundImage.themeColor === 0) {
      return '#1C6CE0';
    }
    return presetColor[BackgroundImage.themeColor].accentColor;
  }

  private refresh(): void {
    this.cloudState = huaweiCloudVault.getState();
    this.autoSyncEnabled = this.cloudState.cloudSyncEnabled;
    this.tongjiUid = accountInfoProvider.getUID();
    this.hasTongjiPwd = accountInfoProvider.hasCredentials();
    this.canvasCount = canvasAccountStore.listAccounts().length;
    this.courseCount = canvasAccountStore.listCourses().length;
    this.hasCloudRecord = huaweiCloudVault.hasCloudVaultRecord();
  }

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
    } catch (_e) {
      // ignore
    }
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 14 }) {
          // 1. 系统华为云凭据同步主卡片（直连系统华为账号 AssetStoreKit TRUSTED_ACCOUNT）
          Column({ space: 14 }) {
            Row({ space: 12 }) {
              Stack() {
                Image($r('app.media.cloud_sync'))
                  .width(24)
                  .height(24)
                  .fillColor(this.readableAccent())
              }
              .width(46)
              .height(46)
              .borderRadius(23)
              .backgroundColor('#1F1C6CE0')

              Column({ space: 3 }) {
                Row({ space: 8 }) {
                  Text('华为云凭据同步')
                    .fontSize(17)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.normal_text'))
                  Text('端到端加密')
                    .fontSize(11)
                    .fontColor($r('app.color.green'))
                    .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                    .borderRadius(8)
                    .backgroundColor('#1F549159')
                }
                Text('自动复用本机系统已登录的华为账号云密钥链，无需重复登录')
                  .fontSize(12)
                  .fontColor($r('app.color.transparent_text'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .width('100%')

            Column({ space: 8 }) {
              Row() {
                Text('同济统一认证账号')
                  .fontSize(13)
                  .fontColor($r('app.color.transparent_text'))
                  .layoutWeight(1)
                Text(this.hasTongjiPwd ? `已配置 (${this.tongjiUid})` : '未配置')
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.hasTongjiPwd ? $r('app.color.green') : $r('app.color.transparent_text'))
              }
              .width('100%')

              Row() {
                Text('Canvas 课堂签到凭据')
                  .fontSize(13)
                  .fontColor($r('app.color.transparent_text'))
                  .layoutWeight(1)
                Text(`${this.canvasCount} 个账号 · ${this.courseCount} 个分组`)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.normal_text'))
              }
              .width('100%')

              Row() {
                Text('最近同步')
                  .fontSize(13)
                  .fontColor($r('app.color.transparent_text'))
                  .layoutWeight(1)
                Text(this.cloudState.lastSyncAt > 0
                  ? formatTimestamp(this.cloudState.lastSyncAt)
                  : (this.hasCloudRecord ? '云端已有备份记录' : '尚未同步'))
                  .fontSize(12)
                  .fontColor($r('app.color.transparent_text'))
              }
              .width('100%')

              Row() {
                Text('同步通道')
                  .fontSize(13)
                  .fontColor($r('app.color.transparent_text'))
                  .layoutWeight(1)
                Text(this.cloudState.lastSyncMode !== ''
                  ? this.cloudState.lastSyncMode
                  : '系统华为账号云密钥链 (待同步)')
                  .fontSize(12)
                  .fontColor(this.cloudState.lastSyncMode.includes('TRUSTED_ACCOUNT')
                    ? $r('app.color.green')
                    : $r('app.color.transparent_text'))
              }
              .width('100%')
            }
            .padding(12)
            .width('100%')
            .borderRadius(14)
            .backgroundColor(BackgroundImage.subtleBgColor)

            Row() {
              Column({ space: 2 }) {
                Text('凭据变更时自动同步到华为云')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.normal_text'))
                Text('通过系统 AssetStoreKit 华为账号可信云密钥链加密存储')
                  .fontSize(11)
                  .fontColor($r('app.color.transparent_text'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Toggle({ type: ToggleType.Switch, isOn: $$this.autoSyncEnabled })
                .selectedColor(this.primaryButtonBg())
                .onChange((val: boolean) => {
                  huaweiCloudVault.setCloudSyncEnabled(val);
                  if (val) {
                    const res = huaweiCloudVault.syncToHuaweiCloud();
                    this.statusBanner = res.message;
                    this.statusIsError = !res.success;
                    this.refresh();
                  }
                })
            }
            .width('100%')

            Row({ space: 10 }) {
              Button('立即同步到华为云')
                .height(42)
                .layoutWeight(1)
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .backgroundColor(Color.Transparent)
                .linearGradient({
                  angle: 90,
                  colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
                })
                .borderRadius(21)
                .onClick(() => {
                  const res = huaweiCloudVault.syncToHuaweiCloud();
                  this.statusBanner = res.message;
                  this.statusIsError = !res.success;
                  this.refresh();
                  this.toast(res.message);
                })

              Button('从华为云恢复')
                .buttonStyle(ButtonStyleMode.NORMAL)
                .height(42)
                .layoutWeight(1)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.readableAccent())
                .borderRadius(21)
                .onClick(() => {
                  const res = huaweiCloudVault.restoreFromHuaweiCloud();
                  this.statusBanner = res.message;
                  this.statusIsError = !res.success;
                  this.refresh();
                  this.toast(res.message);
                })
            }
            .width('100%')

            if (this.statusBanner !== '') {
              Text(this.statusBanner)
                .fontSize(12)
                .lineHeight(18)
                .fontColor(this.statusIsError ? $r('app.color.red') : this.readableAccent())
                .width('100%')
                .padding(10)
                .borderRadius(10)
                .backgroundColor(BackgroundImage.subtleBgColor)
            }

            Button('清除云端已保存凭据')
              .buttonStyle(ButtonStyleMode.TEXTUAL)
              .fontSize(13)
              .fontColor($r('app.color.red'))
              .onClick(() => {
                huaweiCloudVault.clearHuaweiCloudVault();
                this.statusBanner = '已清除华为云端凭据记录';
                this.statusIsError = false;
                this.refresh();
                this.toast('已清除云端凭据');
              })
          }
          .padding(16)
          .width('100%')
          .borderRadius(18)
          .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
          .backgroundColor(BackgroundImage.cardBgColor)
          .border({
            width: BackgroundImage.cardBorderWidth,
            color: BackgroundImage.cardBorderColor
          })

          // 2. 华为云空间加密文件备份（.tjvault）
          Column({ space: 10 }) {
            Text('华为云空间加密文件备份 (.tjvault)')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.normal_text'))
              .width('100%')

            Text('将同济账号密码与全部 Canvas 凭据用你设定的口令做 AES-128-CBC 加密，直接存入「华为云盘」或从云盘解密恢复，重装或换机零丢失。')
              .fontSize(12)
              .lineHeight(18)
              .fontColor($r('app.color.transparent_text'))
              .width('100%')

            TextInput({ text: this.vaultPassphrase, placeholder: '输入加密/解密口令（至少 4 位）' })
              .type(InputType.Password)
              .onChange((val: string) => {
                this.vaultPassphrase = val;
              })

            Row({ space: 10 }) {
              Button('加密保存到云盘')
                .height(40)
                .layoutWeight(1)
                .fontSize(14)
                .fontColor(Color.White)
                .backgroundColor(this.primaryButtonBg())
                .borderRadius(20)
                .onClick(async () => {
                  const res = await huaweiCloudVault.exportEncryptedVaultToCloudDrive(
                    this.resolveAbilityContext(),
                    this.vaultPassphrase
                  );
                  this.statusBanner = res.message;
                  this.statusIsError = !res.success;
                  this.toast(res.message);
                })

              Button('从云盘解密恢复')
                .buttonStyle(ButtonStyleMode.NORMAL)
                .height(40)
                .layoutWeight(1)
                .fontSize(14)
                .fontColor(this.readableAccent())
                .borderRadius(20)
                .onClick(async () => {
                  const res = await huaweiCloudVault.importEncryptedVaultFromCloudDrive(
                    this.resolveAbilityContext(),
                    this.vaultPassphrase
                  );
                  this.statusBanner = res.message;
                  this.statusIsError = !res.success;
                  this.refresh();
                  this.toast(res.message);
                })
            }
            .width('100%')
          }
          .padding(16)
          .width('100%')
          .borderRadius(18)
          .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
          .backgroundColor(BackgroundImage.cardBgColor)
          .border({
            width: BackgroundImage.cardBorderWidth,
            color: BackgroundImage.cardBorderColor
          })
        }
        .padding({ left: 14, right: 14, top: 12, bottom: 24 })
        .width('100%')
      }
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .width('100%')
      .height('100%')
    }
    .title('华为云凭据同步', {
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .backButtonIcon($r('app.media.close'))
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.refresh();
    })
    .onShown(() => {
      this.refresh();
    })
  }
}
