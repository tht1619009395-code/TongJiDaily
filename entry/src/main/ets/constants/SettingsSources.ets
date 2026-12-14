import ItemData from '../view/SettingsComponent';

export enum SettingId {
  OAuthAccount = 0,
  ShowCheckIn,
  ShowRecentCourse,
  ShowExamDetail,
  ThemeSetting,
  AddDesktopForm,
  WebAutoDarkMode,
  WebBackPress,
  DefaultUA,
  ClearCalendar,
  AddClassNotification,
  AddExamNotification,
  StorageStat,
  Help,
  About,
  ExitApp,
  ShowTodo = 16,
  AutoSync,
  ShowSecondClass,
  ShowCanvasSignIn,
  HuaweiCloud,
  CanvasAccounts,
  HomeCards,
  CalendarSync,
  DataBackup,
  MyPhone,
}

export class SettingToggle {
  id: SettingId;
  prefKey: string;

  constructor(id: SettingId, prefKey: string) {
    this.id = id;
    this.prefKey = prefKey;
  }
}

/** 设置页需要渲染开关的项：id → UnifiedPreferences 键；未列出的 id 不渲染开关 */
export const SETTING_TOGGLES: SettingToggle[] = [
  new SettingToggle(SettingId.ShowRecentCourse, 'showRecentCourse'),
  new SettingToggle(SettingId.ShowExamDetail, 'showExamDetail'),
  new SettingToggle(SettingId.ShowTodo, 'showTodo'),
  new SettingToggle(SettingId.ShowCanvasSignIn, 'showCanvasSignIn'),
  new SettingToggle(SettingId.ShowSecondClass, 'showSecondClass'),
  new SettingToggle(SettingId.WebBackPress, 'webBackPress'),
];

export function toggleConfigOf(id: number): SettingToggle | undefined {
  for (let i = 0; i < SETTING_TOGGLES.length; i++) {
    if (SETTING_TOGGLES[i].id === id) return SETTING_TOGGLES[i];
  }
  return undefined;
}

export class SettingsData {
  getSettingListData(): Array<Array<ItemData>> {
    let settingListData: ItemData[][] = [
      [
        new ItemData(SettingId.ThemeSetting, $r('app.string.immersion_appearance_setting'), $r('app.media.penshape')),
        new ItemData(SettingId.HomeCards, $r('app.string.home_cards_setting'), $r('app.media.house')),
        new ItemData(SettingId.AddDesktopForm, $r('app.string.add_desktop_form'), $r('app.media.heart_square_stack_fill'))
      ],
      [
        new ItemData(SettingId.CalendarSync, $r('app.string.calendar_sync_setting'), $r('app.media.calendar')),
        new ItemData(SettingId.WebBackPress, $r('app.string.web_back_press'), $r('app.media.browser'), $r('app.string.setting_toggle'))
      ],
      [
        new ItemData(SettingId.DataBackup, $r('app.string.data_backup_setting'), $r('app.media.archive')),
        new ItemData(SettingId.StorageStat, $r('app.string.storage_stat'), $r('app.media.storage')),
        new ItemData(SettingId.MyPhone, $r('app.string.my_phone_setting'), $r('app.media.mobile')),
        new ItemData(SettingId.Help, $r('app.string.help'), $r('app.media.questionmark_circle')),
        new ItemData(SettingId.About, $r('app.string.about'), $r('app.media.info_circle'))
      ]
    ];
    return settingListData;
  }
}

export default new SettingsData();
