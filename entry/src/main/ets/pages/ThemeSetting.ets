import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import UnifiedPreferences from '../utils/UnifyPreference';
import BackgroundImage, {
  computeAutoBrightFactor,
  IMMERSION_BALANCED,
  IMMERSION_STRONG,
  IMMERSION_WEAK,
  presetColor,
  resolveDarkMode
} from '../utils/BgImageManager';
import { ImmersiveAtmosphere } from '../view/ImmersiveAtmosphere';

@Builder
export function ThemeBuilder(_name: string, param?: number[]) {
  if (param) {
    ThemeSetting({ windowWidth: param[0], windowHeight: param[1] });
  } else {
    ThemeSetting();
  }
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

function blurStyleToNum(ori: BlurStyle | undefined): number {
  switch (ori) {
    case BlurStyle.NONE:
      return 0;
    case BlurStyle.COMPONENT_ULTRA_THIN:
      return 1;
    case BlurStyle.COMPONENT_THIN:
      return 2;
    case BlurStyle.COMPONENT_REGULAR:
      return 3;
    case BlurStyle.COMPONENT_THICK:
      return 4;
    case BlurStyle.COMPONENT_ULTRA_THICK:
      return 5;
    default:
      return 3;
  }
}

function numToBlurStyle(num: number): BlurStyle {
  switch (num) {
    case 0:
      return BlurStyle.NONE;
    case 1:
      return BlurStyle.COMPONENT_ULTRA_THIN;
    case 2:
      return BlurStyle.COMPONENT_THIN;
    case 3:
      return BlurStyle.COMPONENT_REGULAR;
    case 4:
      return BlurStyle.COMPONENT_THICK;
    case 5:
      return BlurStyle.COMPONENT_ULTRA_THICK;
    default:
      return BlurStyle.COMPONENT_REGULAR;
  }
}

@Entry
@Component
struct ThemeSetting {
  @State sliderNum: number = blurStyleToNum(UnifiedPreferences.getNumberSync('BlurLevel', BlurStyle.COMPONENT_REGULAR));
  @State opacityNum: number = UnifiedPreferences.getNumberSync('OpacityLevel', 100);
  @State isShown: boolean = BackgroundImage.showImage;
  @State imgPreview: ResourceStr = BackgroundImage.imgPath === '' ? '' : fileUri.getUriFromPath(BackgroundImage.imgPath);
  @State blurNum: BlurStyle = UnifiedPreferences.getNumberSync('BlurLevel', BlurStyle.COMPONENT_REGULAR);
  @State imgBrightness: number = UnifiedPreferences.getNumberSync('BackgroundBrightness', 100);
  @State showBlurSlider: boolean = BackgroundImage.backgroundBlur;
  @State autoDecBright: boolean = BackgroundImage.autoDecBright;
  @State pickedAvgBrightness: number = -1;
  @State showWarning: boolean = false;

  @State colorMode: number = BackgroundImage.colorMode;
  @State adaptSplit: number = UnifiedPreferences.getNumberSync('AdaptSplit', NavigationMode.Auto);

  // 沉浸光感（强 / 均衡 / 弱）与鸿蒙原生粒子特效
  @State immersionLevel: number = BackgroundImage.immersionLevel;
  @State particleEnabled: boolean = BackgroundImage.particleEnabled;

  private selectResult: string | undefined = undefined;
  private oriImgPath: string = '';
  private imageSize: number = 0;
  windowWidth: number = 1840;
  windowHeight: number = 2800;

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

  private previewBrightnessFactor(): number {
    const avgBrightness = this.selectResult !== undefined ? this.pickedAvgBrightness : BackgroundImage.avgBrightness;
    return computeAutoBrightFactor(avgBrightness, this.autoDecBright, this.previewIsDark());
  }

  private handleApply(): void {
    this.confirmAndApply().then(() => {
      try {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.apply_in_real_time') });
      } catch (_e) {
        // ignore
      }
    }).catch(() => {
      try {
        this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
      } catch (_e) {
        // ignore
      }
    });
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
          // 顶部实时沉浸光感 & 鸿蒙原生粒子预览舞台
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

            if (this.isShown && this.imgPreview !== '') {
              Image(this.imgPreview)
                .width('100%')
                .height('100%')
                .objectFit(ImageFit.Cover)
                .opacity(this.imgBrightness / 100 * this.previewBrightnessFactor())
                .animation({ duration: 300, curve: Curve.EaseOut })
                .onComplete((value) => {
                  if (value !== undefined) {
                    const maxDim = Math.max(value.width, value.height);
                    const minDim = Math.min(value.width, value.height);
                    this.showWarning = minDim > this.windowWidth * 3 || maxDim > this.windowHeight * 3 || this.imageSize > 50000000;
                  } else {
                    this.showWarning = false;
                  }
                })
            }

            // 实时运行鸿蒙原生粒子 + 沉浸光感层
            ImmersiveAtmosphere({
              level: this.immersionLevel,
              particleEnabled: this.particleEnabled,
              isDark: true,
              previewMode: true
            })

            // 前景模拟玻璃卡片（直观展示模糊/透明/光感层级）
            Column({ space: 10 }) {
              Row({ space: 8 }) {
                Text('沉浸光感预览')
                  .fontSize('16fp')
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .layoutWeight(1)
                Text(this.immersionLabel())
                  .fontSize('11fp')
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
                  .padding({ left: 10, right: 10, top: 3, bottom: 3 })
                  .borderRadius(10)
                  .backgroundColor('#33FFFFFF')
              }
              .width('100%')

              Row({ space: 10 }) {
                Column({ space: 3 }) {
                  Text('同济蓝 · 济事通')
                    .fontSize('13fp')
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                  Text(this.particleEnabled ? '鸿蒙原生 GPU 粒子特效运行中' : '粒子特效已关闭 · 仅保留沉浸光感')
                    .fontSize('11fp')
                    .fontColor('#D9FFFFFF')
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text(this.particleEnabled ? '粒子 ON' : '粒子 OFF')
                  .fontSize('11fp')
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.particleEnabled ? '#86EFAC' : '#CBD5E1')
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                  .borderRadius(9)
                  .backgroundColor('#2B0B1A33')
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 12, bottom: 12 })
              .borderRadius(16)
              .backgroundBlurStyle(this.isShown && this.showBlurSlider ? this.blurNum : BlurStyle.COMPONENT_THIN)
              .backgroundColor('#24FFFFFF')
              .opacity(this.isShown && !this.showBlurSlider ? this.opacityNum / 100 : 1)
              .border({ width: 0.8, color: '#40FFFFFF' })
            }
            .width('100%')
            .padding(16)
          }
          .width('100%')
          .height('168vp')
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
                  .height('54vp')
                  .justifyContent(FlexAlign.Center)
                  .borderRadius(14)
                  .backgroundColor(this.immersionLevel === opt.level
                    ? Color.Transparent
                    : (BackgroundImage.darkMode ? '#16243A' : '#F4F8FF'))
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
                Text('开启 ArkUI 原生光点粒子，密度与亮度随沉浸光感三档联动')
                  .fontSize('11.5fp')
                  .fontColor($r('app.color.transparent_text'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Toggle({ type: ToggleType.Switch, isOn: $$this.particleEnabled })
                .selectedColor(presetColor[0].accentColor)
                .onChange((val: boolean) => {
                  BackgroundImage.setParticleEnabled(val);
                })
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .borderRadius(14)
            .backgroundColor($r('app.color.normal_background'))
          }
          .padding(16)
          .width('100%')
          .borderRadius(20)
          .backgroundBlurStyle(BackgroundImage.blurLevel)
          .backgroundColor(BackgroundImage.blurLevel === undefined ? $r('app.color.grid_background') : Color.Transparent)
          .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)

          // 2. 深浅色外观模式（统一 Bento 3 列选择卡）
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
                .height('84vp')
                .justifyContent(FlexAlign.Center)
                .borderRadius(16)
                .backgroundColor(this.colorMode === item.mode
                  ? Color.Transparent
                  : (BackgroundImage.darkMode ? '#16243A' : '#F4F8FF'))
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
          .backgroundBlurStyle(BackgroundImage.blurLevel)
          .backgroundColor(BackgroundImage.blurLevel === undefined ? $r('app.color.grid_background') : Color.Transparent)
          .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)

          // 3. 自定义背景图（精简统一卡片，去除旧占位图）
          Column({ space: 12 }) {
            Row({ space: 8 }) {
              Column()
                .width(3.5)
                .height(14)
                .borderRadius(2)
                .backgroundColor(this.readableAccent())
              Text($r('app.string.custom_background'))
                .fontSize('15fp')
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.normal_text'))
                .layoutWeight(1)
              Toggle({ isOn: $$this.isShown, type: ToggleType.Switch })
                .selectedColor(presetColor[0].accentColor)
                .onChange((value: boolean) => {
                  if (BackgroundImage.imgPath === '' && this.selectResult === undefined && value) {
                    this.isShown = false;
                    this.selectImage();
                  }
                })
            }
            .width('100%')

            Row({ space: 10 }) {
              Button($r('app.string.pick_image'))
                .height(38)
                .layoutWeight(1)
                .fontSize('13.5fp')
                .fontWeight(FontWeight.Medium)
                .fontColor(Color.White)
                .backgroundColor(presetColor[0].accentColor)
                .borderRadius(19)
                .onClick(() => this.selectImage())

              if (this.isShown || this.imgPreview !== '') {
                Button('清除背景')
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .height(38)
                  .fontSize('13.5fp')
                  .fontColor($r('app.color.red'))
                  .borderRadius(19)
                  .onClick(() => {
                    this.isShown = false;
                    this.imgPreview = '';
                    this.selectResult = undefined;
                    this.oriImgPath = '';
                    BackgroundImage.deleteBackgroundImage();
                    BackgroundImage.refreshDisplay();
                  })
              }
            }
            .width('100%')

            if (this.isShown) {
              Column({ space: 10 }) {
                Row({ space: 8 }) {
                  Button('透明叠加')
                    .layoutWeight(1)
                    .height(32)
                    .fontSize('12.5fp')
                    .fontColor(!this.showBlurSlider ? Color.White : $r('app.color.normal_text'))
                    .backgroundColor(!this.showBlurSlider ? presetColor[0].accentColor : $r('app.color.grid_background'))
                    .borderRadius(16)
                    .onClick(() => {
                      this.showBlurSlider = false;
                    })
                  Button('高斯模糊')
                    .layoutWeight(1)
                    .height(32)
                    .fontSize('12.5fp')
                    .fontColor(this.showBlurSlider ? Color.White : $r('app.color.normal_text'))
                    .backgroundColor(this.showBlurSlider ? presetColor[0].accentColor : $r('app.color.grid_background'))
                    .borderRadius(16)
                    .onClick(() => {
                      this.showBlurSlider = true;
                    })
                }
                .width('100%')

                Row({ space: 8 }) {
                  if (this.showBlurSlider) {
                    Text($r('app.string.grid_background_blur'))
                      .fontSize('12.5fp')
                      .fontColor($r('app.color.transparent_text'))
                    Slider({
                      value: this.sliderNum,
                      min: 0,
                      max: 5,
                      step: 1,
                      style: SliderStyle.InSet
                    })
                      .showSteps(true)
                      .layoutWeight(1)
                      .selectedColor(presetColor[0].accentColor)
                      .onChange((value: number) => {
                        this.sliderNum = value;
                        this.blurNum = numToBlurStyle(value);
                      })
                  } else {
                    Text($r('app.string.grid_background_opacity'))
                      .fontSize('12.5fp')
                      .fontColor($r('app.color.transparent_text'))
                    Slider({
                      value: this.opacityNum,
                      min: 25,
                      max: 100,
                      step: 1,
                      style: SliderStyle.InSet
                    })
                      .showTips(true, `${this.opacityNum}%`)
                      .layoutWeight(1)
                      .selectedColor(presetColor[0].accentColor)
                      .onChange((value: number) => {
                        this.opacityNum = value;
                      })
                  }
                }
                .width('100%')

                Row({ space: 8 }) {
                  Text($r('app.string.basic_brightness'))
                    .fontSize('12.5fp')
                    .fontColor($r('app.color.transparent_text'))
                  Slider({
                    value: this.imgBrightness,
                    min: 0,
                    max: 100,
                    step: 1,
                    style: SliderStyle.InSet
                  })
                    .showTips(true, `${this.imgBrightness}%`)
                    .layoutWeight(1)
                    .selectedColor(presetColor[0].accentColor)
                    .onChange((value: number) => {
                      this.imgBrightness = value;
                    })
                }
                .width('100%')

                Row() {
                  Text($r('app.string.auto_decrease_background_brightness'))
                    .fontSize('13fp')
                    .fontColor($r('app.color.normal_text'))
                    .layoutWeight(1)
                  Toggle({ isOn: $$this.autoDecBright, type: ToggleType.Switch })
                    .selectedColor(presetColor[0].accentColor)
                }
                .width('100%')

                if (this.showWarning) {
                  Text($r('app.string.too_large_bg_image'))
                    .fontColor($r('app.color.red'))
                    .fontSize('12fp')
                    .width('100%')
                }
              }
              .padding(12)
              .width('100%')
              .borderRadius(14)
              .backgroundColor($r('app.color.normal_background'))
            }
          }
          .padding(16)
          .width('100%')
          .borderRadius(20)
          .backgroundBlurStyle(BackgroundImage.blurLevel)
          .backgroundColor(BackgroundImage.blurLevel === undefined ? $r('app.color.grid_background') : Color.Transparent)
          .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)

          // 4. 宽屏分栏布局适配
          Column({ space: 12 }) {
            this.sectionHeader('分栏布局模式', '')

            Row({ space: 10 }) {
              Column({ space: 4 }) {
                Image($r('app.media.resize'))
                  .width(22)
                  .height(22)
                  .fillColor(this.adaptSplit === NavigationMode.Auto ? Color.White : this.readableAccent())
                Text($r('app.string.adapt_window_width'))
                  .fontSize('13fp')
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.adaptSplit === NavigationMode.Auto ? Color.White : $r('app.color.normal_text'))
              }
              .layoutWeight(1)
              .height('72vp')
              .justifyContent(FlexAlign.Center)
              .borderRadius(16)
              .backgroundColor(this.adaptSplit === NavigationMode.Auto
                ? Color.Transparent
                : (BackgroundImage.darkMode ? '#16243A' : '#F4F8FF'))
              .linearGradient(this.adaptSplit === NavigationMode.Auto ? {
                angle: 135,
                colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
              } : undefined)
              .border({
                width: this.adaptSplit === NavigationMode.Auto ? 0 : 0.8,
                color: BackgroundImage.darkMode ? '#265CA4FF' : '#140B4EA2'
              })
              .onClick(() => {
                this.adaptSplit = NavigationMode.Auto;
              })

              Column({ space: 4 }) {
                Image($r('app.media.full_screen'))
                  .width(22)
                  .height(22)
                  .fillColor(this.adaptSplit === NavigationMode.Stack ? Color.White : this.readableAccent())
                Text($r('app.string.force_stack_mode'))
                  .fontSize('13fp')
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.adaptSplit === NavigationMode.Stack ? Color.White : $r('app.color.normal_text'))
              }
              .layoutWeight(1)
              .height('72vp')
              .justifyContent(FlexAlign.Center)
              .borderRadius(16)
              .backgroundColor(this.adaptSplit === NavigationMode.Stack
                ? Color.Transparent
                : (BackgroundImage.darkMode ? '#16243A' : '#F4F8FF'))
              .linearGradient(this.adaptSplit === NavigationMode.Stack ? {
                angle: 135,
                colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
              } : undefined)
              .border({
                width: this.adaptSplit === NavigationMode.Stack ? 0 : 0.8,
                color: BackgroundImage.darkMode ? '#265CA4FF' : '#140B4EA2'
              })
              .onClick(() => {
                this.adaptSplit = NavigationMode.Stack;
              })
            }
            .width('100%')
          }
          .padding(16)
          .width('100%')
          .borderRadius(20)
          .backgroundBlurStyle(BackgroundImage.blurLevel)
          .backgroundColor(BackgroundImage.blurLevel === undefined ? $r('app.color.grid_background') : Color.Transparent)
          .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)

          // 底部主保存应用按钮
          Button('保存并立即应用')
            .width('100%')
            .height(46)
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
      backgroundBlurStyle: BackgroundImage.blurLevel,
      backgroundColor: BackgroundImage.blurLevel === undefined ? BackgroundImage.titleBackgroundColor : Color.Transparent
    })
    .backButtonIcon($r('app.media.close'))
    .menus(this.menuItems)
    .backgroundColor(BackgroundImage.blurLevel === undefined ? $r('app.color.normal_background') : Color.Transparent)
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }

  private async confirmAndApply(): Promise<void> {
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

    let pickedImgPath: string | undefined = undefined;
    if (this.selectResult !== undefined) {
      try {
        pickedImgPath = BackgroundImage.basicDir + `/backgroundImage_${Date.now()}`;
        await fileIo.copyFile(this.oriImgPath, pickedImgPath);
      } catch (error) {
        pickedImgPath = undefined;
        console.error('Copy image failed:', JSON.stringify(error));
      }
    }

    if (pickedImgPath !== undefined) {
      BackgroundImage.cleanBackgroundFiles(pickedImgPath);
      BackgroundImage.imgPath = pickedImgPath;
      if (this.pickedAvgBrightness >= 0) {
        BackgroundImage.avgBrightness = this.pickedAvgBrightness;
      }
      UnifiedPreferences.putSync('ImagePath', pickedImgPath, false);
      if (this.pickedAvgBrightness >= 0) {
        UnifiedPreferences.putSync('ImageAvgBrightness', this.pickedAvgBrightness, false);
      }
    }

    BackgroundImage.showImage = this.isShown;
    BackgroundImage.backgroundBlur = this.showBlurSlider;
    BackgroundImage.themeColor = 0;
    BackgroundImage.autoDecBright = this.autoDecBright;
    BackgroundImage.immersionLevel = this.immersionLevel;
    BackgroundImage.particleEnabled = this.particleEnabled;

    UnifiedPreferences.putSync('ShowImage', this.isShown, false);
    UnifiedPreferences.putSync('BackgroundBlur', this.showBlurSlider, false);
    UnifiedPreferences.putSync('BlurLevel', this.blurNum, false);
    UnifiedPreferences.putSync('OpacityLevel', this.opacityNum, false);
    UnifiedPreferences.putSync('ThemeColor', 0, false);
    UnifiedPreferences.putSync('BackgroundBrightness', this.imgBrightness, false);
    UnifiedPreferences.putSync('AutoDecBright', this.autoDecBright, false);
    UnifiedPreferences.putSync('AdaptSplit', this.adaptSplit, false);
    UnifiedPreferences.putSync('ImmersionLevel', this.immersionLevel, false);
    UnifiedPreferences.putSync('ParticleEnabled', this.particleEnabled, false);
    UnifiedPreferences.flush();

    BackgroundImage.refreshDisplay();
    AppStorage.setOrCreate('adaptSplit', this.adaptSplit);
  }

  private selectImage(): void {
    try {
      const photoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      photoSelectOptions.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      photoSelectOptions.maxSelectNumber = 1;
      const photoPicker = new photoAccessHelper.PhotoViewPicker();
      photoPicker.select(photoSelectOptions).then((photoSelectResult: photoAccessHelper.PhotoSelectResult) => {
        if (photoSelectResult.photoUris[0] !== undefined) {
          this.selectResult = photoSelectResult.photoUris[0];
          this.oriImgPath = new fileUri.FileUri(this.selectResult).path;
          this.imageSize = fileIo.statSync(this.oriImgPath).size;
          this.imgPreview = photoSelectResult.photoUris[0];
          this.isShown = true;
          this.pickedAvgBrightness = -1;
          BackgroundImage.calculateBrightnessByDownSample(this.oriImgPath).then((avg: number) => {
            if (this.selectResult === photoSelectResult.photoUris[0]) {
              this.pickedAvgBrightness = avg;
            }
          }).catch((err: BusinessError) => {
            console.error(`Calculate image brightness failed: ${JSON.stringify(err)}`);
          });
        }
      }).catch((err: BusinessError) => {
        console.error(`PhotoViewPicker failed: ${JSON.stringify(err)}`);
      });
    } catch (error) {
      console.error(`PhotoViewPicker failed: ${JSON.stringify(error)}`);
    }
  }
}
