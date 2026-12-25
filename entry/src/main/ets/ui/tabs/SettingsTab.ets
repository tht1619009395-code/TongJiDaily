import { common } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { APP_VERSION_TAG, ImmersionLevelValue, ThemeModeValue } from '../../core/models/AppModels';
import AppState from '../../core/store/AppState';
import { AVATAR_PRESETS, AvatarPresetOption, pickCustomAvatarFromGallery, resolveAvatarSource } from '../../core/system/AvatarManager';
import { clearTongjiCalendarEvents, syncCoursesToCalendar, syncExamsToCalendar } from '../../core/system/CalendarSync';
import HuaweiCloudSync from '../../core/system/HuaweiCloudSync';
import { exportLocalBackup, importLocalBackup } from '../../core/system/ZipBackup';
import { SegmentedPill, SheetHeaderBar } from '../components/CommonWidgets';
import { LiquidGlassCard } from '../components/LiquidGlass';

@ComponentV2
export struct SettingsTab {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local showAuthSheet: boolean = false;
  @Local showImmersionSheet: boolean = false;
  @Local showCalendarSheet: boolean = false;
  @Local showBackupSheet: boolean = false;
  @Local editNick: string = '';
  @Local editUid: string = '';
  @Local editPwd: string = '';

  private themeIndex(): number {
    if (AppState.settings.themeMode === 1) {
      return 0;
    }
    if (AppState.settings.themeMode === 2) {
      return 1;
    }
    return 2;
  }

  private toast(msg: string): void {
    this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2200 });
  }

  @Builder
  settingRow(title: string, trailing: string, onTap: () => void) {
    Row() {
      Text(title)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      if (trailing !== '') {
        Text(trailing)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ right: 6 })
      }
      Image($r('app.media.chevron_right'))
        .width(15)
        .height(15)
        .opacity(0.6)
    }
    .width('100%')
    .constraintSize({ minHeight: 48 })
    .onClick(onTap)
  }

  @Builder
  authSheetBuilder() {
    Column({ space: 12 }) {
      SheetHeaderBar({
        title: '昵称、头像与统一认证',
        onClose: () => { this.showAuthSheet = false; }
      })

      // 自定义头像预览与相册选择
      Row({ space: 12 }) {
        Image(resolveAvatarSource(AppState.settings.avatarUri))
          .width(56)
          .height(56)
          .borderRadius(28)
          .objectFit(ImageFit.Cover)
          .border({ width: 1.2, color: $r('app.color.accent') })

        Column({ space: 5 }) {
          Text('个人头像')
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Button('从系统相册选择照片')
            .height(32)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.accent'))
            .backgroundColor($r('app.color.accent_soft'))
            .borderRadius(999)
            .onClick(async () => {
              const uri = await pickCustomAvatarFromGallery();
              if (uri !== '') {
                AppState.updateSettings({ avatarUri: uri });
                this.toast('已更换自定义相册头像');
              }
            })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding(10)
      .borderRadius(14)
      .backgroundColor($r('app.color.inner_bg'))

      // 内置精选头像快捷切换
      Row({ space: 8 }) {
        ForEach(AVATAR_PRESETS, (opt: AvatarPresetOption) => {
          Column({ space: 4 }) {
            Image(opt.res)
              .width(38)
              .height(38)
              .borderRadius(19)
              .objectFit(ImageFit.Cover)
              .border({
                width: AppState.settings.avatarUri === opt.id ? 2 : 0.6,
                color: AppState.settings.avatarUri === opt.id ? $r('app.color.accent') : $r('app.color.card_border')
              })
            Text(opt.label)
              .fontSize(10)
              .fontColor(AppState.settings.avatarUri === opt.id ? $r('app.color.accent') : $r('app.color.text_secondary'))
              .maxLines(1)
          }
          .layoutWeight(1)
          .onClick(() => {
            AppState.updateSettings({ avatarUri: opt.id });
            this.toast(`已切换头像：${opt.label}`);
          })
        }, (opt: AvatarPresetOption) => `av_${opt.id || 'default'}`)
      }
      .width('100%')

      Text('账号与密码通过 HarmonyOS AssetStoreKit 硬件安全库仅加密保存在本机，用于内置校园网页自动填充。')
        .fontSize(11.5)
        .fontColor($r('app.color.text_secondary'))
        .width('100%')

      TextInput({ text: this.editNick, placeholder: '首页显示昵称' })
        .onChange((v: string) => { this.editNick = v; })
      TextInput({ text: this.editUid, placeholder: '同济学号 / 工号' })
        .onChange((v: string) => { this.editUid = v; })
      TextInput({ text: this.editPwd, placeholder: '统一身份认证密码（留空则不修改）' })
        .type(InputType.Password)
        .onChange((v: string) => { this.editPwd = v; })

      Row({ space: 10 }) {
        if (AppState.studentId !== '') {
          Button('清除凭据')
            .fontColor($r('app.color.danger'))
            .backgroundColor($r('app.color.danger_soft'))
            .layoutWeight(1)
            .onClick(() => {
              AppState.clearUnifiedAuth();
              this.editUid = '';
              this.editPwd = '';
              this.toast('已清除本地凭据');
            })
        }
        Button('安全保存')
          .fontColor(Color.White)
          .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
          .layoutWeight(1)
          .onClick(() => {
            AppState.updateSettings({ nickname: this.editNick.trim() || '同济人' });
            if (this.editUid.trim() !== '' && this.editPwd !== '') {
              AppState.saveUnifiedAuth(this.editUid.trim(), this.editPwd);
              if (AppState.settings.cloudSyncEnabled) {
                HuaweiCloudSync.uploadToHuaweiCloud();
              }
            }
            this.showAuthSheet = false;
            this.toast('已安全保存至硬件加密库');
          })
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 28 })
  }

  @Builder
  immersionSheetBuilder() {
    Column({ space: 12 }) {
      SheetHeaderBar({
        title: '沉浸光感与原生粒子',
        onClose: () => { this.showImmersionSheet = false; }
      })

      SegmentedPill({
        options: ['弱 · 省电', '均衡 · 舒适', '强 · 流光'],
        selectedIndex: AppState.settings.immersionLevel,
        onSelect: (idx: number) => {
          AppState.setImmersion(idx as ImmersionLevelValue, AppState.settings.particlesEnabled);
        }
      })

      Row() {
        Text('顶部鸿蒙原生星光粒子')
          .fontSize(15)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: AppState.settings.particlesEnabled })
          .selectedColor($r('app.color.accent'))
          .onChange((v: boolean) => {
            AppState.setImmersion(AppState.settings.immersionLevel, v);
          })
      }
      .width('100%')
      .padding({ left: 14, right: 12, top: 8, bottom: 8 })
      .borderRadius(12)
      .backgroundColor($r('app.color.inner_bg'))
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 28 })
  }

  @Builder
  calendarSheetBuilder() {
    Column({ space: 10 }) {
      SheetHeaderBar({
        title: '系统日历同步',
        onClose: () => { this.showCalendarSheet = false; }
      })
      Text('将本学期 11 节次课表与考试安排一键写入系统日历提醒，或清理全部「[同济绳网]」日程。')
        .fontSize(12.5)
        .fontColor($r('app.color.text_secondary'))
        .width('100%')

      Button('写入本学期上课日程')
        .width('100%')
        .height(44)
        .fontColor(Color.White)
        .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
        .onClick(async () => {
          const ctx = AppState.getHostContext();
          if (ctx === null) {
            return;
          }
          const n = await syncCoursesToCalendar(ctx as common.UIAbilityContext, AppState.semester, AppState.courses);
          this.toast(n >= 0 ? `已写入 ${n} 条上课日程` : '请先授予系统日历权限');
        })

      Button('写入考试提醒日程')
        .width('100%')
        .height(44)
        .fontColor($r('app.color.accent'))
        .backgroundColor($r('app.color.accent_soft'))
        .onClick(async () => {
          const ctx = AppState.getHostContext();
          if (ctx === null) {
            return;
          }
          const n = await syncExamsToCalendar(ctx as common.UIAbilityContext, AppState.exams);
          this.toast(n >= 0 ? `已写入 ${n} 条考试日程` : '请先授予系统日历权限');
        })

      Button('清除所有同济绳网日程')
        .width('100%')
        .height(44)
        .fontColor($r('app.color.danger'))
        .backgroundColor($r('app.color.danger_soft'))
        .onClick(async () => {
          const ctx = AppState.getHostContext();
          if (ctx === null) {
            return;
          }
          const n = await clearTongjiCalendarEvents(ctx as common.UIAbilityContext);
          this.toast(n >= 0 ? `已清除 ${n} 条日程` : '操作未授权');
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 28 })
  }

  @Builder
  backupSheetBuilder() {
    Column({ space: 10 }) {
      SheetHeaderBar({
        title: '本地数据备份与恢复',
        onClose: () => { this.showBackupSheet = false; }
      })
      Text('导出包含课表、考试、待办、绩点与偏好的纯净 V2 备份文件（不含加密密码），换机一键恢复。')
        .fontSize(12.5)
        .fontColor($r('app.color.text_secondary'))
        .width('100%')

      Button('导出本地备份 (.json)')
        .width('100%')
        .height(44)
        .fontColor(Color.White)
        .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
        .onClick(async () => {
          const ctx = AppState.getHostContext();
          if (ctx === null) {
            return;
          }
          const res = await exportLocalBackup(ctx as common.UIAbilityContext);
          this.toast(res.message);
        })

      Button('从备份文件恢复')
        .width('100%')
        .height(44)
        .fontColor($r('app.color.accent'))
        .backgroundColor($r('app.color.accent_soft'))
        .onClick(async () => {
          const ctx = AppState.getHostContext();
          if (ctx === null) {
            return;
          }
          const res = await importLocalBackup(ctx as common.UIAbilityContext);
          if (res.ok) {
            AppState.reloadAll();
          }
          this.toast(res.message);
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 28 })
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        Text('设置')
          .fontSize(23)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .width('100%')

        // 1. 个人信息与 Canvas 账号
        Column() {
          LiquidGlassCard({ cardRadius: 22, cardPadding: { left: 16, right: 16, top: 12, bottom: 6 } }) {
            Column({ space: 4 }) {
              Row({ space: 12 }) {
                Stack({ alignContent: Alignment.BottomEnd }) {
                  Image(resolveAvatarSource(AppState.settings.avatarUri))
                    .width(54)
                    .height(54)
                    .borderRadius(27)
                    .objectFit(ImageFit.Cover)
                    .border({ width: 1.2, color: $r('app.color.card_border') })
                  Row() {
                    SymbolGlyph($r('sys.symbol.camera'))
                      .fontSize(10)
                      .fontColor([Color.White])
                  }
                  .width(19)
                  .height(19)
                  .borderRadius(10)
                  .justifyContent(FlexAlign.Center)
                  .backgroundColor(AppState.isDark ? '#2563EB' : $r('app.color.accent'))
                  .border({ width: 1.2, color: $r('app.color.card_bg') })
                }

                Column({ space: 3 }) {
                  Text(AppState.settings.nickname || '同济人')
                    .fontSize(18)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  Text(AppState.studentId !== '' ? `学号：${AppState.studentId} · 点击换头像或改认证` : '点击自定义头像、昵称与统一身份认证')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Image($r('app.media.chevron_right')).width(15).height(15).opacity(0.6)
              }
              .width('100%')
              .padding({ top: 4, bottom: 10 })
              .onClick(() => {
                this.editNick = AppState.settings.nickname;
                this.editUid = AppState.studentId;
                this.editPwd = AppState.loadUnifiedPassword();
                this.showAuthSheet = true;
              })

              Divider().color($r('app.color.card_border')).opacity(0.65)

              this.settingRow(
                'Canvas 签到账号',
                AppState.canvasAccounts.length === 0
                  ? '去添加'
                  : `已选 ${AppState.canvasAccounts.filter(a => a.selected).length}/${AppState.canvasAccounts.length}`,
                () => { this.pathStack.pushPath({ name: 'CanvasAccounts' }); }
              )

              Divider().color($r('app.color.card_border')).opacity(0.65)

              this.settingRow(
                '华为账号与云同步',
                AppState.settings.cloudSyncEnabled
                  ? '自动同步中'
                  : (AppState.settings.cloudLastSyncAt > 0 ? '已备份' : '未开启'),
                () => { this.pathStack.pushPath({ name: 'HuaweiCloud' }); }
              )
            }
            .width('100%')
          }
        }
        .width('100%')
        .bindSheet($$this.showAuthSheet, this.authSheetBuilder(), {
          height: SheetSize.FIT_CONTENT,
          dragBar: true,
          showClose: false,
          backgroundColor: $r('app.color.card_bg')
        })

        // 2. 外观与沉浸特效
        Column() {
          LiquidGlassCard({ cardRadius: 22, cardPadding: { left: 16, right: 16, top: 14, bottom: 6 } }) {
            Column({ space: 10 }) {
              Text('外观模式')
                .fontSize(12.5)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')

              SegmentedPill({
                options: ['浅色', '深色', '跟随系统'],
                selectedIndex: this.themeIndex(),
                onSelect: (idx: number) => {
                  const modes: ThemeModeValue[] = [1, 2, 0];
                  AppState.updateSettings({ themeMode: modes[idx] });
                }
              })

              Divider().color($r('app.color.card_border')).opacity(0.65)

              this.settingRow(
                '沉浸光感与原生粒子',
                ['弱', '均衡', '强'][AppState.settings.immersionLevel],
                () => { this.showImmersionSheet = true; }
              )
            }
            .width('100%')
          }
        }
        .width('100%')
        .bindSheet($$this.showImmersionSheet, this.immersionSheetBuilder(), {
          height: SheetSize.FIT_CONTENT,
          dragBar: true,
          showClose: false,
          backgroundColor: $r('app.color.card_bg')
        })

        // 3. 负一屏卡片、日历与浏览
        Column() {
          LiquidGlassCard({ cardRadius: 22, cardPadding: { left: 16, right: 16, top: 6, bottom: 6 } }) {
            Column() {
              this.settingRow('桌面与负一屏服务卡片', '2×2 / 2×4 / 4×4', () => {
                this.pathStack.pushPath({ name: 'Widgets' });
              })
              Divider().color($r('app.color.card_border')).opacity(0.65)
              this.settingRow('系统日历同步', '写入 / 清理', () => {
                this.showCalendarSheet = true;
              })
              Divider().color($r('app.color.card_border')).opacity(0.65)
              Row() {
                Text('网页中返回直接回首页')
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: AppState.settings.webBackPressHome })
                  .selectedColor($r('app.color.accent'))
                  .onChange((v: boolean) => {
                    AppState.updateSettings({ webBackPressHome: v });
                  })
              }
              .width('100%')
              .constraintSize({ minHeight: 48 })
            }
            .width('100%')
          }
        }
        .width('100%')
        .bindSheet($$this.showCalendarSheet, this.calendarSheetBuilder(), {
          height: SheetSize.FIT_CONTENT,
          dragBar: true,
          showClose: false,
          backgroundColor: $r('app.color.card_bg')
        })

        // 4. 备份、我的手机、帮助与关于
        Column() {
          LiquidGlassCard({ cardRadius: 22, cardPadding: { left: 16, right: 16, top: 6, bottom: 6 } }) {
            Column() {
              this.settingRow('数据备份与恢复', 'JSON', () => {
                this.showBackupSheet = true;
              })
              Divider().color($r('app.color.card_border')).opacity(0.65)
              this.settingRow('我的手机', deviceInfo.marketName || deviceInfo.productModel || '', () => {
                this.pathStack.pushPath({ name: 'MyPhone' });
              })
              Divider().color($r('app.color.card_border')).opacity(0.65)
              this.settingRow('使用帮助', '', () => {
                this.pathStack.pushPath({ name: 'Help' });
              })
              Divider().color($r('app.color.card_border')).opacity(0.65)
              this.settingRow('关于「同济绳网」', APP_VERSION_TAG, () => {
                this.pathStack.pushPath({ name: 'About' });
              })
            }
            .width('100%')
          }
        }
        .width('100%')
        .bindSheet($$this.showBackupSheet, this.backupSheetBuilder(), {
          height: SheetSize.FIT_CONTENT,
          dragBar: true,
          showClose: false,
          backgroundColor: $r('app.color.card_bg')
        })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: AppState.topInsetVp + 10, bottom: AppState.bottomInsetVp + 104 })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
