import { common, ConfigurationConstant } from '@kit.AbilityKit';
import UnifiedPreferences from '../utils/UnifyPreference';
import BackgroundImage, {
  IMMERSION_BALANCED,
  IMMERSION_STRONG,
  IMMERSION_WEAK,
  presetColor,
  resolveDarkMode
} from '../utils/BgImageManager';
import { ImmersiveAtmosphere } from '../view/ImmersiveAtmosphere';

@Builder
export function ThemeBuilder(_name: string, _param?: number[]) {
  ThemeSetting();
}

interface ImmersionOption {
  level: number;
  label: string;
  desc: string;
}

interface AppearanceOption {
  mode: number;
  label: string;
  icon: Resource;
}

const IMMERSION_OPTIONS: ImmersionOption[] = [
  { level: IMMERSION_WEAK, label: '弱', desc: '轻柔省电' },
  { level: IMMERSION_BALANCED, label: '均衡', desc: '柔和舒适' },
  { level: IMMERSION_STRONG, label: '强', desc: '璀璨流光' }
];

const APPEARANCE_OPTIONS: AppearanceOption[] = [
  { mode: ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT, label: '浅色', icon: $r('app.media.brightness') },
  { mode: ConfigurationConstant.ColorMode.COLOR_MODE_DARK, label: '深色', icon: $r('app.media.moon') },
  { mode: ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET, label: '跟随系统', icon: $r('app.media.follow_system') }
];

@Entry
@Component
struct ThemeSetting {
  @State colorMode: number = BackgroundImage.colorMode;
  @State immersionLevel: number = BackgroundImage.immersionLevel;
  @State particleEnabled: boolean = BackgroundImage.particleEnabled;

  pathStack: NavPathStack = new NavPathStack();

  menuItems: Array<NavigationMenuItem> = [
    {
      value: $r('app.string.ok_and_apply'),
      icon: $r('app.media.checkmark'),
      action: () => {
        this.handleApply();
      }
    }
  ];

  private readableAccent(): string {
    if (this.previewIsDark()) {
      return '#5CA4FF';
    }
    return presetColor[0].accentColor;
  }

  private previewIsDark(): boolean {
    try {
      return resolveDarkMode(this.colorMode, this.getUIContext().getHostContext() as Context);
    } catch (_e) {
      return BackgroundImage.darkMode;
    }
  }

  private immersionLabel(): string {
    if (this.immersionLevel === IMMERSION_STRONG) {
      return '强 · EXQUISITE';
    }
    if (this.immersionLevel === IMMERSION_WEAK) {
      return '弱 · SMOOTH';
    }
    return '均衡 · GENTLE';
  }

  private handleApply(): void {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (this.colorMode !== BackgroundImage.colorMode) {
        try {
          context.getApplicationContext().setColorMode(this.colorMode);
        } catch (error) {
          console.error(`SetColorMode ERROR: ${JSON.stringify(error)}`);
        }
        UnifiedPreferences.putSync('ColorMode', this.colorMode, false);
        BackgroundImage.colorMode = this.colorMode;
        BackgroundImage.syncDarkMode(context);
      }

      BackgroundImage.themeColor = 0;
      BackgroundImage.immersionLevel = this.immersionLevel;
      BackgroundImage.particleEnabled = this.particleEnabled;

      UnifiedPreferences.putSync('ThemeColor', 0, false);
      UnifiedPreferences.putSync('ImmersionLevel', this.immersionLevel, false);
      UnifiedPreferences.putSync('ParticleEnabled', this.particleEnabled, false);
      UnifiedPreferences.flush();

      BackgroundImage.refreshDisplay();
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.apply_in_real_time') });
    } catch (_e) {
      try {
        this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
      } catch (_err) {
        // ignore
      }
    }
  }

  @Builder
  private sectionHeader(title: string, badge: string) {
    Row({ space: 8 }) {
      Column()
        .width(3.5)
        .height(14)
        .borderRadius(2)
        .backgroundColor(this.readableAccent())

      Text(title)
        .fontSize('15fp')
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.normal_text'))
        .layoutWeight(1)

      if (badge !== '') {
        Text(badge)
          .fontSize('11fp')
          .fontWeight(FontWeight.Medium)
          .fontColor(this.readableAccent())
          .padding({ left: 8, right: 8, top: 2, bottom: 2 })
          .borderRadius(9)
          .backgroundColor(this.previewIsDark() ? '#225CA4FF' : '#120B4EA2')
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 14 }) {
          // 顶部实时沉浸光感 + 星光粒子预览舞台
          Stack({ alignContent: Alignment.BottomStart }) {
            Column()
              .width('100%')
              .height('100%')
              .linearGradient({
                angle: 135,
                colors: this.previewIsDark()
                  ? [['#0E1D36', 0.0], ['#081224', 1.0]]
                  : [['#1B6FE8', 0.0], ['#0B4EA2', 1.0]]
              })

            ImmersiveAtmosphere({
              level: this.immersionLevel,
              particleEnabled: this.particleEnabled,
              isDark: true,
              previewMode: true,
              hasWallpaper: false
            })

            Column({ space: 12 }) {
              Row({ space: 8 }) {
                Text('沉浸光感实时预览')
                  .fontSize('15fp')
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .layoutWeight(1)
                Text(this.immersionLabel())
                  .fontSize('11fp')
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
                  .padding({ left: 10, right: 10, top: 3, bottom: 3 })
                  .borderRadius(10)
                  .backgroundColor('#33000000')
              }
              .width('100%')

              Row({ space: 10 }) {
                Column({ space: 3 }) {
                  Text('同济蓝 · 同济绳网')
                    .fontSize('14fp')
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                  Text(this.particleEnabled ? '鸿蒙原生星光微粒与沉浸光感已开启' : '仅保留同济蓝沉浸光感')
                    .fontSize('11.5fp')
                    .fontColor('#E6FFFFFF')
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text(this.particleEnabled ? '星光 ON' : '星光 OFF')
                  .fontSize('11fp')
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#86EFAC')
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                  .borderRadius(9)
                  .backgroundColor('#300B1A33')
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 14, bottom: 14 })
              .borderRadius(16)
              .backgroundBlurStyle(BlurStyle.COMPONENT_THIN)
              .backgroundColor('#26FFFFFF')
              .border({
                width: 0.9,
                color: '#45FFFFFF'
              })
            }
            .width('100%')
            .padding(16)
          }
          .width('100%')
          .constraintSize({ minHeight: 162 })
          .borderRadius(22)
          .clip(true)
          .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_SM)

          // 1. 沉浸光感与鸿蒙原生粒子特效卡片
          Column({ space: 14 }) {
            this.sectionHeader('沉浸光感与粒子特效', 'HarmonyOS 原生')

            Column({ space: 8 }) {
              Text('沉浸光感强度')
                .fontSize('13fp')
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.transparent_text'))
                .width('100%')

              Row({ space: 8 }) {
                ForEach(IMMERSION_OPTIONS, (opt: ImmersionOption) => {
                  Column({ space: 3 }) {
                    Text(opt.label)
                      .fontSize('14fp')
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.immersionLevel === opt.level ? Color.White : $r('app.color.normal_text'))
                    Text(opt.desc)
                      .fontSize('10.5fp')
                      .fontColor(this.immersionLevel === opt.level ? '#E6FFFFFF' : $r('app.color.transparent_text'))
                  }
                  .layoutWeight(1)
                  .padding({ top: 11, bottom: 11, left: 6, right: 6 })
                  .justifyContent(FlexAlign.Center)
                  .borderRadius(14)
                  .backgroundColor(this.immersionLevel === opt.level
                    ? Color.Transparent
                    : BackgroundImage.innerCardBgColor)
                  .linearGradient(this.immersionLevel === opt.level ? {
                    angle: 135,
                    colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
                  } : undefined)
                  .border({
                    width: this.immersionLevel === opt.level ? 0 : 0.8,
                    color: BackgroundImage.darkMode ? '#265CA4FF' : '#140B4EA2'
                  })
                  .onClick(() => {
                    this.immersionLevel = opt.level;
                    BackgroundImage.setImmersionLevel(opt.level);
                  })
                }, (opt: ImmersionOption) => `imm_${opt.level}`)
              }
              .width('100%')
            }
            .width('100%')

            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('鸿蒙原生粒子特效')
                  .fontSize('14fp')
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.normal_text'))
                Text('顶部背景轻柔星光微粒，不遮挡卡片正文，随光感三档联动')
                  .fontSize('11.5fp')
                  .fontColor($r('app.color.transparent_text'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Toggle({ type: ToggleType.Switch, isOn: $$this.particleEnabled })
                .selectedColor(BackgroundImage.switchColor)
                .onChange((val: boolean) => {
                  BackgroundImage.setParticleEnabled(val);
                })
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .borderRadius(14)
            .backgroundColor(BackgroundImage.subtleBgColor)
          }
          .padding(16)
          .width('100%')
          .borderRadius(20)
          .backgroundColor(BackgroundImage.cardBgColor)
          .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
          .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)

          // 2. 深浅色外观模式（自适应高度 3 列选择卡）
          Column({ space: 12 }) {
            this.sectionHeader('外观模式', '统一同济蓝')

            Row({ space: 10 }) {
              ForEach(APPEARANCE_OPTIONS, (item: AppearanceOption) => {
                Column({ space: 6 }) {
                  Stack() {
                    Image(item.icon)
                      .width(22)
                      .height(22)
                      .fillColor(this.colorMode === item.mode ? Color.White : this.readableAccent())
                  }
                  .width(38)
                  .height(38)
                  .borderRadius(12)
                  .backgroundColor(this.colorMode === item.mode
                    ? '#2EFFFFFF'
                    : (BackgroundImage.darkMode ? '#1F314D' : '#FFFFFF'))

                  Text(item.label)
                    .fontSize('13fp')
                    .fontWeight(this.colorMode === item.mode ? FontWeight.Bold : FontWeight.Medium)
                    .fontColor(this.colorMode === item.mode ? Color.White : $r('app.color.normal_text'))
                }
                .layoutWeight(1)
                .padding({ top: 14, bottom: 14, left: 6, right: 6 })
                .justifyContent(FlexAlign.Center)
                .borderRadius(16)
                .backgroundColor(this.colorMode === item.mode
                  ? Color.Transparent
                  : BackgroundImage.innerCardBgColor)
                .linearGradient(this.colorMode === item.mode ? {
                  angle: 135,
                  colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
                } : undefined)
                .border({
                  width: this.colorMode === item.mode ? 0 : 0.8,
                  color: BackgroundImage.darkMode ? '#265CA4FF' : '#140B4EA2'
                })
                .onClick(() => {
                  this.colorMode = item.mode;
                })
              }, (item: AppearanceOption) => `mode_${item.mode}`)
            }
            .width('100%')
          }
          .padding(16)
          .width('100%')
          .borderRadius(20)
          .backgroundColor(BackgroundImage.cardBgColor)
          .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
          .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)

          // 底部主保存应用按钮
          Button('保存并立即应用')
            .width('100%')
            .padding({ top: 13, bottom: 13 })
            .fontSize('15fp')
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .backgroundColor(Color.Transparent)
            .linearGradient({
              angle: 90,
              colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
            })
            .borderRadius(23)
            .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_SM)
            .onClick(() => this.handleApply())
        }
        .padding({ left: 14, right: 14, top: 10, bottom: 28 })
        .width('100%')
      }
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
      .width('100%')
      .height('100%')
    }
    .title('个性化外观', {
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .backButtonIcon($r('app.media.close'))
    .menus(this.menuItems)
    .backgroundColor(BackgroundImage.pageBgColor)
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}
