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
import { NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';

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

interface GlassPreset {
  name: string;
  opacity: number;
  blurStep: number;
  brightness: number;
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

const GLASS_PRESETS: GlassPreset[] = [
  { name: '晶莹全透', opacity: 26, blurStep: 0, brightness: 96 },
  { name: '轻薄液态', opacity: 48, blurStep: 1, brightness: 92 },
  { name: '柔和磨砂', opacity: 62, blurStep: 3, brightness: 88 },
  { name: '护眼暗透', opacity: 56, blurStep: 2, brightness: 65 }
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
      return 2;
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
      return BlurStyle.COMPONENT_THIN;
  }
}

function blurStepLabel(step: number): string {
  const labels: string[] = ['无模糊', '超薄', '轻薄', '均衡', '厚磨砂', '超厚'];
  return labels[Math.max(0, Math.min(labels.length - 1, Math.round(step)))];
}

function clampInitialOpacity(raw: number): number {
  if (raw >= 95) {
    return 52;
  }
  return Math.max(15, Math.min(88, Math.round(raw)));
}

@Entry
@Component
struct ThemeSetting {
  @State sliderNum: number = blurStyleToNum(UnifiedPreferences.getNumberSync('BlurLevel', BlurStyle.COMPONENT_THIN));
  @State opacityNum: number = clampInitialOpacity(UnifiedPreferences.getNumberSync('OpacityLevel', 52));
  @State isShown: boolean = BackgroundImage.showImage;
  @State imgPreview: ResourceStr = BackgroundImage.imgPath === '' ? '' : fileUri.getUriFromPath(BackgroundImage.imgPath);
  @State blurNum: BlurStyle = UnifiedPreferences.getNumberSync('BlurLevel', BlurStyle.COMPONENT_THIN);
  @State imgBrightness: number = UnifiedPreferences.getNumberSync('BackgroundBrightness', 92);
  @State autoDecBright: boolean = BackgroundImage.autoDecBright;
  @State pickedAvgBrightness: number = -1;
  @State showWarning: boolean = false;

  @State colorMode: number = BackgroundImage.colorMode;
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

  private previewGlassBg(): string {
    const alpha = Math.max(0.15, Math.min(0.88, this.opacityNum / 100));
    const byteHex = Math.round(alpha * 255).toString(16).toUpperCase().padStart(2, '0');
    return this.previewIsDark() ? `#${byteHex}101A2C` : `#${byteHex}FFFFFF`;
  }

  private previewGlassBlur(): BlurStyle | undefined {
    if (this.sliderNum <= 0) {
      return undefined;
    }
    return this.blurNum;
  }

  private applyLiveGlassDraft(): void {
    if (BackgroundImage.showImage && this.isShown) {
      BackgroundImage.blurLevel = this.sliderNum <= 0 ? undefined : this.blurNum;
      BackgroundImage.opacityLevel = this.opacityNum / 100;
      BackgroundImage.brightness = this.imgBrightness / 100;
      BackgroundImage.effectiveBrightness = BackgroundImage.brightness * BackgroundImage.autoBrightFactor(
        BackgroundImage.avgBrightness,
        this.autoDecBright
      );
    }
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
          // 顶部实时液态玻璃 + 沉浸光感 + 星光粒子预览舞台（自适应高度）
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
                .animation({ duration: 240, curve: Curve.EaseOut })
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

            ImmersiveAtmosphere({
              level: this.immersionLevel,
              particleEnabled: this.particleEnabled,
              isDark: true,
              previewMode: true
            })

            // 模拟前景玻璃卡片（实时反馈不透明度、模糊度与背景透出效果）
            Column({ space: 12 }) {
              Row({ space: 8 }) {
                Text('液态玻璃实时预览')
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
                  Text('同济蓝 · 济事通')
                    .fontSize('14fp')
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.isShown ? $r('app.color.normal_text') : Color.White)
                  Text(this.isShown
                    ? `通透度 ${100 - this.opacityNum}% · ${blurStepLabel(this.sliderNum)}`
                    : (this.particleEnabled ? '鸿蒙原生星光微粒与沉浸光感已开启' : '仅保留同济蓝沉浸光感'))
                    .fontSize('11.5fp')
                    .fontColor(this.isShown ? $r('app.color.transparent_text') : '#E6FFFFFF')
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text(this.isShown ? '透明背景 ON' : (this.particleEnabled ? '星光 ON' : '星光 OFF'))
                  .fontSize('11fp')
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.isShown ? this.readableAccent() : '#86EFAC')
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                  .borderRadius(9)
                  .backgroundColor(this.isShown ? '#220B4EA2' : '#300B1A33')
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 14, bottom: 14 })
              .borderRadius(16)
              .backgroundBlurStyle(this.isShown ? this.previewGlassBlur() : BlurStyle.COMPONENT_THIN)
              .backgroundColor(this.isShown ? this.previewGlassBg() : '#26FFFFFF')
              .border({
                width: 0.9,
                color: this.isShown
                  ? (this.previewIsDark() ? '#40FFFFFF' : '#99FFFFFF')
                  : '#45FFFFFF'
              })
            }
            .width('100%')
            .padding(16)
          }
          .width('100%')
          .constraintSize({ minHeight: 162 })
          .borderRadius(22)
          .clip(true)
          .border({
            width: BackgroundImage.cardBorderWidth,
            color: BackgroundImage.cardBorderColor
          })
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
                    color: BackgroundImage.showImage
                      ? BackgroundImage.cardBorderColor
                      : (BackgroundImage.darkMode ? '#265CA4FF' : '#140B4EA2')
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
                .selectedColor(presetColor[0].accentColor)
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
          .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
          .backgroundColor(BackgroundImage.cardBgColor)
          .border({
            width: BackgroundImage.cardBorderWidth,
            color: BackgroundImage.cardBorderColor
          })
          .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)

          // 2. 自定义透明背景与液态玻璃效果卡片（核心升级：所有界面透出壁纸！）
          Column({ space: 12 }) {
            Row({ space: 8 }) {
              Column()
                .width(3.5)
                .height(14)
                .borderRadius(2)
                .backgroundColor(this.readableAccent())
              Column({ space: 2 }) {
                Text($r('app.string.custom_background'))
                  .fontSize('15fp')
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.normal_text'))
                Text('开启后全应用卡片自动切换为液态毛玻璃，通透呈现底层壁纸')
                  .fontSize('11fp')
                  .fontColor($r('app.color.transparent_text'))
              }
              .alignItems(HorizontalAlign.Start)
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
                .layoutWeight(1)
                .padding({ top: 10, bottom: 10 })
                .fontSize('13.5fp')
                .fontWeight(FontWeight.Medium)
                .fontColor(Color.White)
                .backgroundColor(presetColor[0].accentColor)
                .borderRadius(19)
                .onClick(() => this.selectImage())

              if (this.isShown || this.imgPreview !== '') {
                Button('清除背景')
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .padding({ left: 16, right: 16, top: 10, bottom: 10 })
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
              Column({ space: 12 }) {
                // 4 个一键玻璃通透预设
                Column({ space: 6 }) {
                  Text('一键透明风格预设')
                    .fontSize('12fp')
                    .fontColor($r('app.color.transparent_text'))
                    .width('100%')

                  Row({ space: 6 }) {
                    ForEach(GLASS_PRESETS, (preset: GlassPreset) => {
                      Text(preset.name)
                        .layoutWeight(1)
                        .textAlign(TextAlign.Center)
                        .fontSize('12fp')
                        .fontWeight(this.opacityNum === preset.opacity && this.sliderNum === preset.blurStep
                          ? FontWeight.Bold
                          : FontWeight.Medium)
                        .fontColor(this.opacityNum === preset.opacity && this.sliderNum === preset.blurStep
                          ? Color.White
                          : $r('app.color.normal_text'))
                        .padding({ top: 8, bottom: 8, left: 4, right: 4 })
                        .borderRadius(12)
                        .backgroundColor(this.opacityNum === preset.opacity && this.sliderNum === preset.blurStep
                          ? presetColor[0].accentColor
                          : BackgroundImage.innerCardBgColor)
                        .onClick(() => {
                          this.opacityNum = preset.opacity;
                          this.sliderNum = preset.blurStep;
                          this.blurNum = numToBlurStyle(preset.blurStep);
                          this.imgBrightness = preset.brightness;
                          this.applyLiveGlassDraft();
                        })
                    }, (preset: GlassPreset) => preset.name)
                  }
                  .width('100%')
                }
                .width('100%')

                // 卡片透明浓度滑块（越小越透明！）
                Column({ space: 4 }) {
                  Row() {
                    Text('卡片通透度（数值越大越透明）')
                      .fontSize('12.5fp')
                      .fontColor($r('app.color.normal_text'))
                      .layoutWeight(1)
                    Text(`${100 - this.opacityNum}%`)
                      .fontSize('12.5fp')
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.readableAccent())
                  }
                  .width('100%')

                  Slider({
                    value: 100 - this.opacityNum,
                    min: 12,
                    max: 85,
                    step: 1,
                    style: SliderStyle.InSet
                  })
                    .width('100%')
                    .selectedColor(presetColor[0].accentColor)
                    .onChange((val: number) => {
                      this.opacityNum = Math.max(15, Math.min(88, Math.round(100 - val)));
                      this.applyLiveGlassDraft();
                    })
                }
                .width('100%')

                // 毛玻璃模糊强度滑块（0 无模糊 = 晶莹纯透，1~5 渐进磨砂）
                Column({ space: 4 }) {
                  Row() {
                    Text('毛玻璃模糊强度')
                      .fontSize('12.5fp')
                      .fontColor($r('app.color.normal_text'))
                      .layoutWeight(1)
                    Text(blurStepLabel(this.sliderNum))
                      .fontSize('12.5fp')
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.readableAccent())
                  }
                  .width('100%')

                  Slider({
                    value: this.sliderNum,
                    min: 0,
                    max: 5,
                    step: 1,
                    style: SliderStyle.InSet
                  })
                    .showSteps(true)
                    .width('100%')
                    .selectedColor(presetColor[0].accentColor)
                    .onChange((value: number) => {
                      this.sliderNum = value;
                      this.blurNum = numToBlurStyle(value);
                      this.applyLiveGlassDraft();
                    })
                }
                .width('100%')

                // 背景亮度滑块
                Column({ space: 4 }) {
                  Row() {
                    Text($r('app.string.basic_brightness'))
                      .fontSize('12.5fp')
                      .fontColor($r('app.color.normal_text'))
                      .layoutWeight(1)
                    Text(`${this.imgBrightness}%`)
                      .fontSize('12.5fp')
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.readableAccent())
                  }
                  .width('100%')

                  Slider({
                    value: this.imgBrightness,
                    min: 20,
                    max: 100,
                    step: 1,
                    style: SliderStyle.InSet
                  })
                    .width('100%')
                    .selectedColor(presetColor[0].accentColor)
                    .onChange((value: number) => {
                      this.imgBrightness = value;
                      this.applyLiveGlassDraft();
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
              .backgroundColor(BackgroundImage.subtleBgColor)
            }
          }
          .padding(16)
          .width('100%')
          .borderRadius(20)
          .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
          .backgroundColor(BackgroundImage.cardBgColor)
          .border({
            width: BackgroundImage.cardBorderWidth,
            color: BackgroundImage.cardBorderColor
          })
          .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)

          // 3. 深浅色外观模式（自适应高度 3 列选择卡）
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
                    : (BackgroundImage.showImage
                      ? (BackgroundImage.darkMode ? '#701F314D' : '#CCFFFFFF')
                      : (BackgroundImage.darkMode ? '#1F314D' : '#FFFFFF')))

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
                  color: BackgroundImage.showImage
                    ? BackgroundImage.cardBorderColor
                    : (BackgroundImage.darkMode ? '#265CA4FF' : '#140B4EA2')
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
          .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
          .backgroundColor(BackgroundImage.cardBgColor)
          .border({
            width: BackgroundImage.cardBorderWidth,
            color: BackgroundImage.cardBorderColor
          })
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
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .backButtonIcon($r('app.media.close'))
    .menus(this.menuItems)
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop())
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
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
    BackgroundImage.backgroundBlur = this.sliderNum > 0;
    BackgroundImage.themeColor = 0;
    BackgroundImage.autoDecBright = this.autoDecBright;
    BackgroundImage.immersionLevel = this.immersionLevel;
    BackgroundImage.particleEnabled = this.particleEnabled;

    UnifiedPreferences.putSync('ShowImage', this.isShown, false);
    UnifiedPreferences.putSync('BackgroundBlur', this.sliderNum > 0, false);
    UnifiedPreferences.putSync('BlurLevel', this.blurNum, false);
    UnifiedPreferences.putSync('OpacityLevel', this.opacityNum, false);
    UnifiedPreferences.putSync('ThemeColor', 0, false);
    UnifiedPreferences.putSync('BackgroundBrightness', this.imgBrightness, false);
    UnifiedPreferences.putSync('AutoDecBright', this.autoDecBright, false);
    UnifiedPreferences.putSync('ImmersionLevel', this.immersionLevel, false);
    UnifiedPreferences.putSync('ParticleEnabled', this.particleEnabled, false);
    UnifiedPreferences.flush();

    BackgroundImage.refreshDisplay();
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
