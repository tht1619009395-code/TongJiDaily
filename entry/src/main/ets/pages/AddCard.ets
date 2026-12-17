import { AddFormMenuItem } from "@kit.ArkUI";
import { formBindingData, formInfo, formProvider } from "@kit.FormKit";
import { BusinessError, deviceInfo } from "@kit.BasicServicesKit";
import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import { NAV_WALLPAPER_BG_OPTIONS, NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import {
  buildLiveScheduleCardPayload,
  refreshAllScheduleForms,
  ScheduleCardCourseItem,
  ScheduleCardPayload,
  SCHEDULE_FORM_NAME
} from '../utils/FormCardManager';

@Builder
export function AddCardBuilder() {
  if (deviceInfo.deviceType === 'phone') {
    AddCard({ cardSize: { maxWidth: 320, maxHeight: 158 } });
  } else if (deviceInfo.deviceType === 'tablet') {
    AddCard({ cardSize: { maxWidth: 360, maxHeight: 170 } });
  } else {
    AddCard({ cardSize: { maxWidth: 412, maxHeight: 184 } });
  }
}

@Entry
@Component
struct AddCard {
  cardSize: ConstraintSizeOptions | undefined;
  @State selectedScheduleDimension: number = formInfo.FormDimension.Dimension_2_4;
  @State previewData: ScheduleCardPayload = buildLiveScheduleCardPayload(formInfo.FormDimension.Dimension_2_4, 0, 0);

  aboutToAppear(): void {
    this.previewData = buildLiveScheduleCardPayload(this.selectedScheduleDimension, 0, 0);
  }

  private openSystemCardManager(formName: string, dimension: number): void {
    try {
      formProvider.openFormManager({
        bundleName: 'com.tongji.daily',
        abilityName: 'EntryFormAbility',
        parameters: {
          'ohos.extra.param.key.form_dimension': dimension,
          'ohos.extra.param.key.form_name': formName,
          'ohos.extra.param.key.module_name': 'entry'
        }
      });
    } catch (error) {
      const err = error as BusinessError;
      this.getUIContext().getPromptAction().showToast({
        message: `无法直接唤起卡片管理（${err.code ?? ''}），请在桌面右滑进入负一屏 → 卡片「+」搜索「同济绳网」添加`,
        duration: 3200
      });
    }
  }

  @Builder CardMenu(cardType: number, bindComponent: string, formName: string, dimension: number) {
    Menu() {
      AddFormMenuItem({
        bundleName: 'com.tongji.daily',
        abilityName: 'EntryFormAbility',
        parameters: {
          'ohos.extra.param.key.form_dimension': dimension, // 2=2*2, 3=2*4, 4=4*4
          'ohos.extra.param.key.form_name': formName,
          'ohos.extra.param.key.module_name': 'entry'
        }
      },
      bindComponent, {
        formBindingData: formBindingData.createFormBindingData(cardType),
        callback: (error: BusinessError, _formId) => {
          if (error.code === 0) {
            this.getUIContext().getPromptAction().showToast({ message: '已添加到桌面' });
          } else {
            this.getUIContext().getPromptAction().showToast({ message: '添加失败，原因：' + error.message });
          }
        }
      })
    }
  }

  @Builder PreviewCourseChip(course: ScheduleCardCourseItem) {
    Row({ space: 5 }) {
      Column()
        .width(3)
        .height(24)
        .borderRadius(2)
        .backgroundColor(course.color || '#0B4EA2')
      Column({ space: 1 }) {
        Text(course.name)
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.normal_text'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(course.location !== '' ? `${course.timeRange} · ${course.location}` : course.timeRange)
          .fontSize(9.5)
          .fontColor($r('app.color.transparent_text'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 5, right: 5, top: 3, bottom: 3 })
    .borderRadius(7)
    .backgroundColor($r('app.color.help_context'))
  }

  @Builder SimulateScheduleCard() {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        Text(this.previewData.title || '今明课程')
          .fontSize(13.5)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.normal_text'))
        if (this.previewData.weekLabel !== '') {
          Text(this.previewData.weekLabel)
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.active_text'))
            .backgroundColor($r('app.color.list_item_count_background'))
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(8)
        }
        Blank()
        Text(this.previewData.lastRefresh || '实时同步')
          .fontSize(10)
          .fontColor($r('app.color.transparent_text'))
        Image($r('app.media.refresh'))
          .width(15)
          .height(15)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Row() {
        Column({ space: 4 }) {
          Row({ space: 4 }) {
            Column().width(6).height(6).borderRadius(3).backgroundColor($r('app.color.green'))
            Text(this.previewData.todayDateLabel)
              .fontSize(10.5)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.green'))
              .maxLines(1)
              .layoutWeight(1)
            Text(`${this.previewData.todayCount}节`)
              .fontSize(9.5)
              .fontColor($r('app.color.green'))
          }
          .width('100%')

          if (this.previewData.todayCourse.length === 0) {
            Text('今日无课 · 好好休息')
              .fontSize(10.5)
              .fontColor($r('app.color.transparent_text'))
              .margin({ top: 14 })
          } else {
            ForEach(this.previewData.todayCourse.slice(0, 2), (course: ScheduleCardCourseItem, idx: number) => {
              this.PreviewCourseChip(course)
            }, (course: ScheduleCardCourseItem, idx: number) => `pt_${idx}_${course.name}`)
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Divider()
          .vertical(true)
          .strokeWidth(1)
          .color($r('app.color.grid_border'))
          .margin({ left: 6, right: 6 })

        Column({ space: 4 }) {
          Row({ space: 4 }) {
            Column().width(6).height(6).borderRadius(3).backgroundColor($r('app.color.active_text'))
            Text(this.previewData.tomorrowDateLabel)
              .fontSize(10.5)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.active_text'))
              .maxLines(1)
              .layoutWeight(1)
            Text(`${this.previewData.tomorrowCount}节`)
              .fontSize(9.5)
              .fontColor($r('app.color.active_text'))
          }
          .width('100%')

          if (this.previewData.tomorrowCourse.length === 0) {
            Text('明日无课 · 可自由安排')
              .fontSize(10.5)
              .fontColor($r('app.color.transparent_text'))
              .margin({ top: 14 })
          } else {
            ForEach(this.previewData.tomorrowCourse.slice(0, 2), (course: ScheduleCardCourseItem, idx: number) => {
              this.PreviewCourseChip(course)
            }, (course: ScheduleCardCourseItem, idx: number) => `pm_${idx}_${course.name}`)
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .layoutWeight(1)
      .alignItems(VerticalAlign.Top)
    }
    .width('100%')
    .height('100%')
  }

  @Builder SimulateCard(title: ResourceStr, hint: ResourceStr, hintImage: ResourceStr) {
    Column({ space: 4 }) {
      Row() {
        Text(title)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .height(20)
          .padding({ right: 4 })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Text('0')
          .textAlign(TextAlign.Center)
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('sys.color.ohos_id_color_emphasize'))
          .backgroundColor($r('app.color.list_item_count_background'))
          .width(24)
          .height(16)
          .borderRadius(8)

        Text('点击右侧按钮刷新')
          .opacity(0.8)
          .fontSize(12)
          .margin({ right: 4 })
          .textAlign(TextAlign.End)
          .layoutWeight(1)

        Image($r('app.media.refresh'))
          .width(20)
          .height(20)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .justifyContent(FlexAlign.SpaceBetween)
      .padding({ bottom: 2 })

      List() {
        ListItem() {
          Column() {
            Image(hintImage)
              .height(60)
              .autoResize(true)
            Text(hint)
          }
          .justifyContent(FlexAlign.Center)
        }
        .width('100%')
        .height('100%')
        .padding({ top: 12, bottom: 12 })
      }
      .width('100%')
      .height('100%')
      .alignListItem(ListItemAlign.Center)
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
    }
  }

  @Builder DimensionChip(label: string, dimValue: number) {
    Text(label)
      .fontSize(12)
      .fontWeight(this.selectedScheduleDimension === dimValue ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.selectedScheduleDimension === dimValue ? Color.White : $r('app.color.normal_text'))
      .backgroundColor(this.selectedScheduleDimension === dimValue ? $r('app.color.active_text') : $r('app.color.help_context'))
      .padding({ left: 12, right: 12, top: 5, bottom: 5 })
      .borderRadius(14)
      .onClick(() => {
        this.selectedScheduleDimension = dimValue;
        this.previewData = buildLiveScheduleCardPayload(dimValue, 0, 0);
      })
  }

  pathStack: NavPathStack = new NavPathStack();
  build() {
    NavDestination() {
      Scroll() {
        Column() {
          // 负一屏添加指引卡片
          Column({ space: 6 }) {
            Text('如何添加到「负一屏（智慧助手·今天）」与桌面')
              .fontSize(14.5)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.active_text'))
            Text('1. 负一屏添加：手机桌面右滑进入「负一屏」→ 在「卡片」专区点右上角「+」→ 搜索「同济绳网」→ 选择「今明课程」（推荐 2×4 或 4×4）添加到负一屏。')
              .fontSize(12.5)
              .fontColor($r('app.color.normal_text'))
              .lineHeight(18)
            Text('2. 一键添加：点击下方「前往系统卡片管理」或直接点击下方卡片预览，可选择 2×2 / 2×4 / 4×4 尺寸快速添加。')
              .fontSize(12.5)
              .fontColor($r('app.color.transparent_text'))
              .lineHeight(18)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(12)
          .borderRadius(16)
          .backgroundColor($r('app.color.help_context'))
          .margin({ bottom: 8 })

          Row({ space: 5 }) {
            Image($r('app.media.class_card'))
              .height(30);
            Text('今明课程卡片（支持负一屏）')
              .fontSize(18)
              .fontWeight(FontWeight.Bold);
            Divider()
              .layoutWeight(1);
          }
          .margin({ top: 10, bottom: 6 })
          .width('100%')

          Text('同屏展示今日与明日课程、当前教学周、上课中/下节状态与教室地点；每小时自动刷新，并在你修改课表或返回桌面时实时同步。')
            .fontSize(12.5)
            .fontColor($r('app.color.transparent_text'))
            .margin({ bottom: 8 })
            .padding({ left: 4, right: 4 })

          Row({ space: 8 }) {
            this.DimensionChip('2×2 切换卡', formInfo.FormDimension.Dimension_2_2)
            this.DimensionChip('2×4 负一屏宽卡', formInfo.FormDimension.Dimension_2_4)
            this.DimensionChip('4×4 详览大卡', formInfo.FormDimension.Dimension_4_4)
          }
          .width('100%')
          .justifyContent(FlexAlign.Start)
          .margin({ bottom: 10 })

          Column() {
            this.SimulateScheduleCard()
          }
          .padding({ top: 10, bottom: 10, left: 12, right: 12 })
          .width('100%')
          .height('100%')
          .constraintSize(this.cardSize)
          .borderRadius(20)
          .backgroundColor($r('app.color.grid_background'))
          .border({ width: 1, color: $r('app.color.grid_border') })
          .id('ClassCard')
          .bindMenu(this.CardMenu(0, 'ClassCard', SCHEDULE_FORM_NAME, this.selectedScheduleDimension))

          Row({ space: 8 }) {
            Button('打开系统卡片管理（负一屏 / 桌面）')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .backgroundColor($r('app.color.active_text'))
              .fontColor(Color.White)
              .layoutWeight(1)
              .height(38)
              .onClick(() => {
                this.openSystemCardManager(SCHEDULE_FORM_NAME, this.selectedScheduleDimension);
              })

            Button('立即同步')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .backgroundColor($r('app.color.help_context'))
              .fontColor($r('app.color.active_text'))
              .height(38)
              .onClick(() => {
                this.previewData = buildLiveScheduleCardPayload(this.selectedScheduleDimension, 0, 0);
                refreshAllScheduleForms(this.getUIContext().getHostContext());
                this.getUIContext().getPromptAction().showToast({ message: '已向桌面与负一屏课程卡片推送最新课表' });
              })
          }
          .width('100%')
          .margin({ top: 10, bottom: 4 })

          Row({ space: 5 }) {
            Image($r('app.media.exam_card'))
              .height(30);
            Text('考试卡片')
              .fontSize(18)
              .fontWeight(FontWeight.Bold);
            Divider()
              .layoutWeight(1);
          }
          .margin({ top: 16, bottom: 5 })
          .width('100%')

          Text('大约每 3 小时自动刷新一次；点击卡片可直达考试页面。由于系统限制，若设备处于锁屏状态，则解锁后刷新，或者小概率不刷新。')
            .fontSize(12.5)
            .fontColor($r('app.color.transparent_text'))
            .margin({ bottom: 6 })
            .padding({ left: 4, right: 4 })

          Column() {
            this.SimulateCard($r('app.string.exam_info_display_name'), $r('app.string.no_exam_info1'), $r('app.media.no_exam1'))
          }
          .padding({ top: 12, left: 12, right: 12 })
          .width('100%')
          .height('100%')
          .constraintSize(this.cardSize)
          .borderRadius(20)
          .backgroundColor($r('app.color.grid_background'))
          .id('ExamCard')
          .bindMenu(this.CardMenu(1, 'ExamCard', 'exam_info', formInfo.FormDimension.Dimension_2_4))

          Row({ space: 5 }) {
            Image($r('app.media.exam_card'))
              .fillColor(presetColor[BackgroundImage.themeColor].accentColor)
              .height(30);
            Text('待办卡片')
              .fontSize(18)
              .fontWeight(FontWeight.Bold);
            Divider()
              .layoutWeight(1);
          }
          .margin({ top: 16, bottom: 5 })
          .width('100%')

          Text('大约每 3 小时自动刷新一次；点击卡片可直达待办页面。由于系统限制，若设备处于锁屏状态，则解锁后刷新，或者小概率不刷新。')
            .fontSize(12.5)
            .fontColor($r('app.color.transparent_text'))
            .margin({ bottom: 6 })
            .padding({ left: 4, right: 4 })

          Column() {
            this.SimulateCard($r('app.string.todo_card_title'), $r('app.string.no_todo_info1'), $r('app.media.lying_on_lounge'))
          }
          .padding({ top: 12, left: 12, right: 12 })
          .width('100%')
          .height('100%')
          .constraintSize(this.cardSize)
          .borderRadius(20)
          .backgroundColor($r('app.color.grid_background'))
          .id('TodoCard')
          .bindMenu(this.CardMenu(2, 'TodoCard', 'todo_info', formInfo.FormDimension.Dimension_2_4))

          Row({ space: 5 }) {
            Image($r('app.media.exam_card'))
              .fillColor(presetColor[BackgroundImage.themeColor].accentColor)
              .height(30);
            Text('快捷方式')
              .fontSize(18)
              .fontWeight(FontWeight.Bold);
            Divider()
              .layoutWeight(1);
          }
          .margin({ top: 16, bottom: 5 })
          .width('100%')

          Text('你也可以按照下图所示步骤，在桌面添加课表和考试的快捷方式，点击快捷方式即可直达相应页面。')
            .fontSize(12.5)
            .fontColor($r('app.color.transparent_text'))
            .margin({ bottom: 6 })
            .padding({ left: 4, right: 4 })

          Image($r('app.media.shortcut'))
            .width('100%')
            .height('100%')
            .constraintSize({ maxWidth: '218px', maxHeight: '346px' })
            .objectFit(ImageFit.Contain)
            .borderRadius(10)
        }
        .width('100%')
        .padding(10)
        .backgroundColor(BackgroundImage.cardBgColor)
        .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
        .border({
          width: BackgroundImage.cardBorderWidth,
          color: BackgroundImage.cardBorderColor
        })
        .borderRadius(23)
      }
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
      .width('100%')
      .padding(9)
    }
    .title($r('app.string.add_desktop_form'), {
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .backButtonIcon($r('app.media.close'))
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop(), NAV_WALLPAPER_BG_OPTIONS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}
