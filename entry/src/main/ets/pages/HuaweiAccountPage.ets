import { common } from '@kit.AbilityKit';
import { hostContext } from '../constants/BasicConstants';
import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import accountInfoProvider from '../utils/Encryption';
import canvasAccountStore from '../utils/canvas/CanvasAccountStore';
import { formatTimestamp } from '../utils/canvas/CanvasHistoryStore';
import huaweiCloudVault, {
  HuaweiAccountState,
  maskHuaweiId
} from '../utils/HuaweiCloudVault';

@Builder
export function HuaweiAccountBuilder(_name: string, _param?: Object) {
  HuaweiAccountPage();
}

@Component
struct HuaweiAccountPage {
  pathStack: NavPathStack = new NavPathStack();
  @State accountState: HuaweiAccountState = huaweiCloudVault.getState();
  @State autoSyncEnabled: boolean = huaweiCloudVault.getState().cloudSyncEnabled;
  @State tongjiUid: string = accountInfoProvider.getUID();
  @State hasTongjiPwd: boolean = accountInfoProvider.hasCredentials();
  @State canvasCount: number = 0;
  @State courseCount: number = 0;
  @State authBusy: boolean = false;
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
    this.accountState = huaweiCloudVault.getState();
    this.autoSyncEnabled = this.accountState.cloudSyncEnabled;
    this.tongjiUid = accountInfoProvider.getUID();
    this.hasTongjiPwd = accountInfoProvider.hasCredentials();
    this.canvasCount = canvasAccountStore.listAccounts().length;
    this.courseCount = canvasAccountStore.listCourses().length;
    this.hasCloudRecord = huaweiCloudVault.hasCloudVaultRecord();
  }

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2600 });
    } catch (_e) {
      // ignore
    }
  }

  private async handleHuaweiLogin(): Promise<void> {
    if (this.authBusy) {
      return;
    }
    this.authBusy = true;
    const outcome = await huaweiCloudVault.signInWithHuaweiID(this.resolveAbilityContext());
    this.authBusy = false;
    this.statusBanner = outcome.message;
    this.statusIsError = !outcome.success;
    this.refresh();
    this.toast(outcome.success ? '华为账号登录成功' : '华为账号登录未完成');
    if (outcome.success) {
      const syncRes = huaweiCloudVault.syncToHuaweiCloud();
      this.refresh();
      this.statusBanner = syncRes.message;
      this.statusIsError = !syncRes.success;
    }
  }

  private async handleHuaweiLogout(): Promise<void> {
    this.authBusy = true;
    const outcome = await huaweiCloudVault.signOutHuaweiID(this.resolveAbilityContext());
    this.authBusy = false;
    this.statusBanner = outcome.message;
    this.statusIsError = !outcome.success;
    this.refresh();
    this.toast(outcome.message);
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 14 }) {
          // 1. 华为账号登录卡片
          Column({ space: 12 }) {
            Row({ space: 12 }) {
              Stack() {
                Image($r('app.media.cloud_sync'))
                  .width(24)
                  .height(24)
                  .fillColor(this.readableAccent())
              }
              .width(44)
              .height(44)
              .borderRadius(22)
              .backgroundColor('#1F1C6CE0')

              Column({ space: 3 }) {
                Text(this.accountState.signedIn ? '已登录华为账号' : '华为账号')
                  .fontSize(17)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.normal_text'))
                Text(this.accountState.signedIn
                  ? `OpenID: ${maskHuaweiId(this.accountState.openID)}`
                  : '登录华为账号，将同济学号密码与 Canvas 凭据安全同步至华为云')
                  .fontSize(12)
                  .fontColor($r('app.color.transparent_text'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .width('100%')

            if (this.accountState.signedIn) {
              Row({ space: 10 }) {
                Text(`登录于 ${formatTimestamp(this.accountState.signedInAt)}`)
                  .fontSize(12)
                  .fontColor($r('app.color.transparent_text'))
                  .layoutWeight(1)

                Button('退出华为账号')
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .fontColor($r('app.color.red'))
                  .fontSize(13)
                  .height(34)
                  .enabled(!this.authBusy)
                  .onClick(() => {
                    this.handleHuaweiLogout();
                  })
              }
              .width('100%')
            } else {
              Button(this.authBusy ? '正在调用华为账号...' : '使用华为账号登录')
                .height(42)
                .width('100%')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .backgroundColor(Color.Transparent)
                .linearGradient({
                  angle: 90,
                  colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
                })
                .borderRadius(21)
                .enabled(!this.authBusy)
                .onClick(() => {
                  this.handleHuaweiLogin();
                })
            }

            if (this.statusBanner !== '') {
              Text(this.statusBanner)
                .fontSize(12)
                .lineHeight(18)
                .fontColor(this.statusIsError ? $r('app.color.red') : this.readableAccent())
                .width('100%')
                .padding(10)
                .borderRadius(10)
                .backgroundColor($r('app.color.normal_background'))
            }
          }
          .padding(16)
          .width('100%')
          .borderRadius(18)
          .backgroundColor($r('app.color.grid_background'))

          // 2. 华为云端密钥链同步卡片（AssetStoreKit TRUSTED_ACCOUNT）
          Column({ space: 12 }) {
            Row() {
              Text('华为云凭据同步')
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.normal_text'))
                .layoutWeight(1)
              Text('端到端加密')
                .fontSize(11)
                .fontColor($r('app.color.green'))
                .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                .borderRadius(8)
                .backgroundColor('#1F549159')
            }
            .width('100%')

            Column({ space: 6 }) {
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
                Text(this.accountState.lastSyncAt > 0
                  ? formatTimestamp(this.accountState.lastSyncAt)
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
                Text(this.accountState.lastSyncMode !== ''
                  ? this.accountState.lastSyncMode
                  : '系统华为账号云密钥链 (待同步)')
                  .fontSize(12)
                  .fontColor(this.accountState.lastSyncMode.includes('TRUSTED_ACCOUNT')
                    ? $r('app.color.green')
                    : $r('app.color.transparent_text'))
              }
              .width('100%')
            }
            .padding(12)
            .width('100%')
            .borderRadius(12)
            .backgroundColor($r('app.color.normal_background'))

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
                .height(40)
                .layoutWeight(1)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(Color.White)
                .backgroundColor(this.primaryButtonBg())
                .onClick(() => {
                  const res = huaweiCloudVault.syncToHuaweiCloud();
                  this.statusBanner = res.message;
                  this.statusIsError = !res.success;
                  this.refresh();
                  this.toast(res.message);
                })

              Button('从华为云恢复')
                .buttonStyle(ButtonStyleMode.NORMAL)
                .height(40)
                .layoutWeight(1)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.readableAccent())
                .onClick(() => {
                  const res = huaweiCloudVault.restoreFromHuaweiCloud();
                  this.statusBanner = res.message;
                  this.statusIsError = !res.success;
                  this.refresh();
                  this.toast(res.message);
                })
            }
            .width('100%')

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
          .backgroundColor($r('app.color.grid_background'))

          // 3. 华为云空间加密文件备份（.tjvault）
          Column({ space: 10 }) {
            Text('华为云空间加密文件备份 (.tjvault)')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.normal_text'))
              .width('100%')

            Text('将同济账号密码与全部 Canvas 凭据用你设定的口令做 AES-128-CBC 加密，直接存入「华为云盘」或从云盘解密恢复，重装或换机零丢失。')
              .fontSize(12)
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
          .backgroundColor($r('app.color.grid_background'))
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
    .title('华为账号与云同步', {
      backgroundBlurStyle: BackgroundImage.blurLevel,
      backgroundColor: BackgroundImage.blurLevel === undefined ? BackgroundImage.titleBackgroundColor : Color.Transparent
    })
    .backButtonIcon($r('app.media.close'))
    .backgroundColor(BackgroundImage.showImage ? Color.Transparent : $r('app.color.normal_background'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.refresh();
    })
    .onShown(() => {
      this.refresh();
    })
  }
}
