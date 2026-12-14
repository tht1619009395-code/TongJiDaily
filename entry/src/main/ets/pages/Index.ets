
import { common, ConfigurationConstant } from '@kit.AbilityKit'
import { ArchiveStatus, exportArchive, importArchive } from '../utils/DataArchive'
import { DATA_MODULES } from '../utils/DataModules'
import { LengthUnit } from '@kit.ArkUI'
import { scanBarcode, scanCore } from '@kit.ScanKit'
import { BusinessError } from '@kit.BasicServicesKit'
import canvasAccountStore, { CANVAS_STORE_UPDATED_EVENT } from '../utils/canvas/CanvasAccountStore'
import huaweiCloudVault from '../utils/HuaweiCloudVault'
import canvasHistoryStore from '../utils/canvas/CanvasHistoryStore'
import { CanvasSignInParams, isSignedCanvasStatus } from '../utils/canvas/CanvasModels'
import { validateCanvasQrUrl } from '../utils/canvas/CanvasSessionCookie'

import * as ScheduleSources from '../constants/ScheduleSources'
import SettingsData, { SettingId, toggleConfigOf } from '../constants/SettingsSources'

import { examAttribute } from '../utils/ExamStorage';
import examManager from '../utils/ExamManager'
import * as FunctionOrder from '../utils/FunctionOrder'
import ScheduleManager from '../utils/Classes/ScheduleManager'
import * as tools from '../utils/tools'
import UnifiedPreferences, {
  AUTO_SYNC_ENABLED_KEY, AUTO_SYNC_EXAM_KEY, AUTO_SYNC_LIBRARY_KEY, AUTO_SYNC_SCHEDULE_KEY,
  AUTO_SYNC_SECOND_CLASS_KEY, millisecondsPerWeek, NICKNAME_KEY, SECOND_CLASS_REMIND_KEY, SHOW_SECOND_CLASS_KEY
} from '../utils/UnifyPreference'
import AutoSyncManager, { AUTO_SYNC_UPDATED_EVENT } from '../utils/sync/AutoSyncManager'
import * as SyncStatusStorage from '../utils/sync/SyncStatusStorage'
import { SourceStatus, SyncSourceId } from '../utils/sync/SyncTypes'
import WriteCalendar from '../utils/WriteCalendar'
import { TodoItem, TodoType, IndexedTodoItem, filterItems, getEffectiveTime, todoTimeDescription, updateItem } from '../utils/TodoStorage'
import * as SecondClassStorage from '../utils/SecondClassStorage';
import { SecondClassActivity } from '../utils/SecondClassStorage';
import * as SecondClassReminder from '../utils/SecondClassReminder';
import { SECOND_CLASS_REMIND_UPDATED_EVENT } from '../utils/SecondClassReminder';
import * as NoticeStore from '../utils/NoticeStore';
import { IndexNotice } from '../utils/NoticeStore';
import { APP_UPDATE_NOTICE_KEY, checkAppUpdate, showAppUpdateDialog } from '../utils/AppUpdate'

import BackgroundImage, { presetColor } from '../utils/BgImageManager'
import { ImmersiveAtmosphere } from '../view/ImmersiveAtmosphere'
import { GridComponent } from '../view/GridComponent'
import { CardContainer } from '../view/home/CardContainer'
import PasswordDialog from '../view/PasswordDialog'
import ItemData from '../view/SettingsComponent'

import display from '@ohos.display'
import { WantAbility } from '../utils/WantAbility'
import { currentAppVersion, currentIteration, initHostContext, deviceType, hostContext } from '../constants/BasicConstants'
import { hdsMaterial, HdsNavigation, HdsNavigationTitleMode, HdsTabs, HdsTabsController, ScrollEffectType } from '@kit.UIDesignKit'
import accountInfoProvider from '../utils/Encryption'
import { LinkSet, LINK, MultiLink } from '../constants/Links'
import { pushIndexPage, pushNewUrl } from '../utils/PageRouter'
import { SearchResultItem, doSearch, SearchResultComponent } from '../view/FunctionSearch'
// import { SplitPlaceholder } from '../view/SplitPlaceholder'

function secondClassTimeText(timestamp: number): string {
  const date = new Date(timestamp);
  const now = new Date();
  const hh = date.getHours().toString().padStart(2, '0');
  const mm = date.getMinutes().toString().padStart(2, '0');
  if (date.getFullYear() === now.getFullYear()) {
    return `${date.getMonth() + 1}月${date.getDate()}日 ${hh}:${mm}`;
  }
  return `${date.getFullYear()}年${date.getMonth() + 1}月${date.getDate()}日 ${hh}:${mm}`;
}

const SECOND_CLASS_HOME_MAX = 3;

function secondClassCountdown(start: number, now: number): string {
  const diff = start - now;
  if (diff <= 0) {
    return '进行中';
  }
  const days = Math.floor(diff / 86400000);
  const hours = Math.floor((diff % 86400000) / 3600000);
  const minutes = Math.floor((diff % 3600000) / 60000);
  if (days > 0) {
    return `${days} 天 ${hours} 时后`;
  }
  if (hours > 0) {
    return `${hours} 时 ${minutes} 分后`;
  }
  return `${minutes} 分后`;
}

// 主界面UI
@Entry
@Component
struct Index {
  private windowRect: display.Display = display.getDefaultDisplaySync();

  @State currentIndex: number = 0; // 当前标签索引 (从0开始), 初始值即为默认标签索引
  private tabsController: HdsTabsController = new HdsTabsController();

  @Provide stuID: string = accountInfoProvider.getUID(); // 以便与教务系统的 studentID 区分开
  @Provide nickname: string = UnifiedPreferences.getSync(NICKNAME_KEY);
  dialogController: CustomDialogController = new CustomDialogController({
    builder: PasswordDialog({
      isFromSetting: true,
    }),
    autoCancel: false,
    gridCount: 4
  });

  /**
   * 函数: 构建 Tab 按钮
   * @param title 按钮文字
   * @param index 标签索引 (从0开始)
   * @param selectedImg 按钮图片 (选中时)
   * @param normalImg 按钮图片 (未选中时)
   */
  @Builder tabBuilder(title: string | Resource, index: number, selectedImg: Resource, normalImg: Resource) {
    Column() {
      // 按钮图片
      Image(this.currentIndex === index ? selectedImg : normalImg)
        .width(28)
        .height(28)
        .objectFit(ImageFit.Contain)
        .draggable(false)
      // 按钮文字
      Text(title)
        .fontSize(10)
        .fontColor(this.currentIndex === index ? $r('app.color.active_text') : $r('app.color.normal_text'))
    }
    .justifyContent(FlexAlign.Center)
    .height('52vp')
    .width('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
    .onClick(() => {
      this.currentIndex = index
      if (index !== 1) {
        this.exitFunctionSearch();
      }
      this.tabsController.changeIndex(this.currentIndex);
    })
  }

  /**
   * 函数: 按当前时间返回问候语
   */
  private greeting(): string {
    const hour = this.currentTime.getHours();
    if (hour < 6) {
      return '辛苦啦';
    } else if (hour < 9) {
      return '早上好';
    } else if (hour < 11) {
      return '上午好';
    } else if (hour < 14) {
      return '中午好';
    } else if (hour < 18) {
      return '下午好';
    }
    return '晚上好';
  }

  /**
   * 函数: 当前 Tab 对应的标题栏文字
   */
  private tabTitle(): ResourceStr {
    switch (this.currentIndex) {
      case 1:
        return $r('app.string.page_function');
      case 2:
        return $r('app.string.page_settings');
      default:
        return this.nickname === '' ? $r('app.string.page_start') : `${this.greeting()}，${this.nickname}`;
    }
  }

  /**
   * 全局资源: 首页
   */
  @State todayCourse: ScheduleSources.classAttribute[] = [];
  @State tomorrowCourse: ScheduleSources.classAttribute[] = [];
  @State exams: examAttribute[] = [];

  @State showRecentCourse: boolean = UnifiedPreferences.getBoolSync('showRecentCourse', true);
  @State showExamDetail: boolean = UnifiedPreferences.getBoolSync('showExamDetail', true);
  @State showTodo: boolean = UnifiedPreferences.getBoolSync('showTodo', true);
  @State showCanvasSignIn: boolean = UnifiedPreferences.getBoolSync('showCanvasSignIn', true);
  @State canvasAccountCount: number = 0;
  @State canvasSelectedCount: number = 0;
  @State canvasLastSummary: string = '暂未执行过 Canvas 课堂签到';
  @State showSecondClass: boolean = UnifiedPreferences.getBoolSync(SHOW_SECOND_CLASS_KEY, false);
  @State secondClassRemindEnabled: boolean = UnifiedPreferences.getBoolSync(SECOND_CLASS_REMIND_KEY, false);
  @State secondClassHitCount: number = 0;
  @State secondClassItems: SecondClassActivity[] = [];
  @State notifications: IndexNotice[] = [];
  @State notificationCount: number = 0;
  @State showNotifications: boolean = false;
  @State showHomeSettings: boolean = false;
  @State showBellSchedule: boolean = false;
  @State showCalendarSheet: boolean = false;
  @State showBackupSheet: boolean = false;
  @State backupBusy: boolean = false;
  @State webBackPress: boolean = UnifiedPreferences.getBoolSync('webBackPress', true);
  @State currentTime: Date = new Date();
  private autoRefreshTimer: number = -1;
  private autoRefreshAlignTimer: number = -1;
  private autoSyncTimer: number = -1;
  private secondClassTimer: number = -1;
  private updateCheckTimer: number = -1;
  private autoSyncListener: ((sourceId: string) => void) | null = null;
  private secondClassListener: (() => void) | null = null;
  private navigationListener: ((path: string) => void) | null = null;
  private secondClassFingerprint: string = '';

  onPageShow(): void { // 切后台回来时也执行，即使不在当前页面
    console.log('test!!!')
    this.nickname = UnifiedPreferences.getSync(NICKNAME_KEY);
    this.refreshInfo(); // 立即刷新，然后计划刷新
    this.refreshTodo(); // 待办独立刷新，不随每分钟自动刷新
    this.refreshCanvasSummary();
    this.refreshNotifications(); // 从设置页返回时同步更新失败等标题栏通知
    this.scheduleAutoRefresh();
  }

  private refreshCanvasSummary(): void {
    try {
      const accounts = canvasAccountStore.listAccounts();
      const selected = canvasAccountStore.getSelectedIds();
      this.canvasAccountCount = accounts.length;
      this.canvasSelectedCount = selected.length;
      const latest = canvasHistoryStore.latestRun();
      if (latest !== undefined) {
        let ok = 0;
        for (let i = 0; i < latest.accounts.length; i++) {
          if (isSignedCanvasStatus(latest.accounts[i].status)) {
            ok++;
          }
        }
        const title = latest.courseName !== '' ? latest.courseName : `课程 ${latest.course}`;
        this.canvasLastSummary = `上次签到：${title}（${ok}/${latest.accounts.length} 成功）`;
      } else {
        this.canvasLastSummary = accounts.length === 0
          ? '点击进入添加同济 Canvas 账号，支持多账号并发扫码签到'
          : '已就绪，点击「直接扫码」即可为已选账号一键签到';
      }
    } catch (_e) {
      // ignore if storage not ready
    }
  }

  private async quickCanvasQrScan(): Promise<void> {
    const selectedIds = canvasAccountStore.getSelectedIds();
    if (selectedIds.length === 0) {
      pushIndexPage(this.pageInfo, 'CanvasSignIn');
      return;
    }
    const options: scanBarcode.ScanOptions = {
      scanTypes: [scanCore.ScanType.QR_CODE, scanCore.ScanType.AZTEC_CODE, scanCore.ScanType.DATAMATRIX_CODE],
      enableMultiMode: false,
      enableAlbum: true
    };
    try {
      const result: scanBarcode.ScanResult = await scanBarcode.startScanForResult(
        this.getUIContext().getHostContext() as common.UIAbilityContext,
        options
      );
      const scanned = (result.originalValue ?? '').trim();
      if (scanned === '') {
        return;
      }
      const check = validateCanvasQrUrl(scanned);
      if (!check.valid) {
        this.getUIContext().getPromptAction().showToast({ message: check.errorMessage, duration: 2200 });
        return;
      }
      const params: CanvasSignInParams = {
        url: check.normalizedUrl,
        accountIds: selectedIds
      };
      this.pageInfo.pushPath({ name: 'CanvasBatchSign', param: params });
    } catch (error) {
      const err = error as BusinessError;
      if (err.code !== 1000500002) {
        this.getUIContext().getPromptAction().showToast({ message: `扫码失败：${err.message ?? err.code}`, duration: 2000 });
      }
    }
  }

  onPageHide(): void {
    console.log('test!!!')
    this.clearAutoRefreshTimers();
  }

  private clearAutoRefreshTimers(): void {
    if (this.autoRefreshAlignTimer !== -1) {
      clearTimeout(this.autoRefreshAlignTimer);
      this.autoRefreshAlignTimer = -1;
    }
    if (this.autoRefreshTimer !== -1) {
      clearInterval(this.autoRefreshTimer);
      this.autoRefreshTimer = -1;
    }
  }

  private scheduleAutoRefresh(): void {
    // 先清掉上一次排定的定时器，避免 onPageShow 多次触发时叠加
    this.clearAutoRefreshTimers();
    // 计算到下一个整分钟（0秒）的延迟
    console.log('test!!!')
    const now = new Date();
    const delay = (60 - now.getSeconds()) * 1000 - now.getMilliseconds();
    this.autoRefreshAlignTimer = setTimeout(() => {
      console.log('test!!!')
      this.autoRefreshAlignTimer = -1;
      this.refreshInfo();
      // 之后每60秒刷新一次
      this.autoRefreshTimer = setInterval(() => {
        this.refreshInfo();
      }, 60000);
    }, delay);
  }

  /** 延后到首帧之后，避免与首页渲染、协议弹窗和版本更新提示竞争 */
  private scheduleAutoSync(): void {
    this.autoSyncTimer = setTimeout(() => {
      this.autoSyncTimer = -1;
      this.requestAutoSync();
    }, 2000);
  }

  /** 第二课堂通知与卡片：自动更新关闭或失败时也用本地快照求值，仅纯本地计算 */
  private scheduleSecondClass(): void {
    this.secondClassTimer = setTimeout(() => {
      this.secondClassTimer = -1;
      this.refreshSecondClass();
    }, 1200);
  }

  /** 冷启动后延后检查应用市场新版本：只往通知面板推条目，不主动弹面板 */
  private scheduleUpdateCheck(): void {
    this.updateCheckTimer = setTimeout(() => {
      this.updateCheckTimer = -1;
      this.requestUpdateCheck();
    }, 3000);
  }

  private requestUpdateCheck(): void {
    checkAppUpdate(this.getUIContext().getHostContext() as common.UIAbilityContext)
      .then((hasUpdate: boolean): void => {
        if (hasUpdate) {
          this.refreshNotifications(); // push 是异步完成的，必须再刷一次角标
        }
      })
      .catch((err: Error): void => {
        console.error(`UpdateCheck ERROR: [${err.name}] ${err.message}`);
      });
  }

  private refreshSecondClass(): void {
    this.showSecondClass = UnifiedPreferences.getBoolSync(SHOW_SECOND_CLASS_KEY, false);
    this.secondClassRemindEnabled = UnifiedPreferences.getBoolSync(SECOND_CLASS_REMIND_KEY, false);
    const snapshot = SecondClassStorage.getSnapshot();
    const now = Date.now();
    const items: SecondClassActivity[] = [];
    for (let i = 0; i < snapshot.activities.length && items.length < SECOND_CLASS_HOME_MAX; i++) {
      const activity = snapshot.activities[i];
      if (activity.applied && activity.endTime > now) {
        items.push(activity);
      }
    }
    this.secondClassItems = items;
    if (this.secondClassRemindEnabled) {
      const evaluation = SecondClassReminder.evaluate(snapshot, now);
      this.secondClassHitCount = evaluation.unacknowledged;
      this.secondClassFingerprint = evaluation.unacknowledgedIds.join('\u0000');
    } else {
      this.secondClassHitCount = 0;
      this.secondClassFingerprint = '';
    }
    this.refreshNotifications();
  }

  /**
   * 把成立的提醒推进标题栏通知收件箱：第二课堂命中提醒 + 自动更新失败/需登录/需兜底。
   * 全部读取本地状态，不发起网络请求；已推送的条目不因状态变化自动消失。
   */
  private refreshNotifications(): void {
    if (this.secondClassRemindEnabled && this.secondClassHitCount > 0) {
      NoticeStore.push({
        key: 'secondClass',
        fingerprint: this.secondClassFingerprint,
        target: 'SecondClassPage',
        title: '第二课堂',
        detail: `有 ${this.secondClassHitCount} 个未报名项目符合筛选条件`,
        meta: '',
        at: Date.now()
      });
    }
    if (UnifiedPreferences.getBoolSync(AUTO_SYNC_ENABLED_KEY, false)) {
      const ids: SyncSourceId[] = ['schedule', 'exam', 'library', 'secondClass'];
      for (let i = 0; i < ids.length; i++) {
        if (!this.syncSourceEnabled(ids[i])) {
          continue;
        }
        const notice = this.syncNoticeOf(ids[i]);
        if (notice !== null) {
          NoticeStore.push(notice);
        }
      }
    }
    this.notifications = NoticeStore.list();
    this.notificationCount = this.notifications.length;
  }

  private syncSourceEnabled(id: SyncSourceId): boolean {
    switch (id) {
      case 'schedule':
        return UnifiedPreferences.getBoolSync(AUTO_SYNC_SCHEDULE_KEY, true);
      case 'exam':
        return UnifiedPreferences.getBoolSync(AUTO_SYNC_EXAM_KEY, true);
      case 'library':
        return UnifiedPreferences.getBoolSync(AUTO_SYNC_LIBRARY_KEY, true);
      case 'secondClass':
        return UnifiedPreferences.getBoolSync(AUTO_SYNC_SECOND_CLASS_KEY, false);
      default:
        return false;
    }
  }

  private syncSourceLabel(id: SyncSourceId): string {
    switch (id) {
      case 'schedule':
        return '课表';
      case 'exam':
        return '考试';
      case 'library':
        return '图书借阅';
      case 'secondClass':
        return '第二课堂';
      default:
        return id;
    }
  }

  /** 仅把失败/需用户处理的状态归入通知；跳过、进行中与用户取消不算失败 */
  private syncNoticeOf(id: SyncSourceId): IndexNotice | null {
    const status: SourceStatus = SyncStatusStorage.getSourceStatus(id);
    let title = '';
    let fallback = '';
    if (status.state === 'failed') {
      title = `${this.syncSourceLabel(id)}更新失败`;
      fallback = '未知错误';
    } else if (status.state === 'need_login') {
      title = `${this.syncSourceLabel(id)}需要重新登录`;
      fallback = '账号或密码可能已变更';
    } else if (status.state === 'need_fallback') {
      title = `${this.syncSourceLabel(id)}需要登录验证`;
      fallback = '请在可见页面完成登录验证';
    } else {
      return null;
    }
    return {
      key: `sync_${id}`,
      // 状态与尝试时间一起构成实例身份：同一实例只推送一次，下次真正尝试才追加新条目
      fingerprint: `${status.state}|${status.lastAttemptAt}`,
      target: 'SyncSettings',
      title: title,
      detail: status.message !== '' ? status.message : fallback,
      meta: status.lastAttemptAt > 0 ? `上次尝试：${secondClassTimeText(status.lastAttemptAt)}` : '',
      at: Date.now()
    };
  }

  private openNotifications(): void {
    this.refreshNotifications();
    this.showNotifications = true;
  }

  private openNotice(item: IndexNotice): void {
    NoticeStore.resolve(item);
    this.refreshNotifications();
    this.showNotifications = false;
    if (item.key === APP_UPDATE_NOTICE_KEY) {
      showAppUpdateDialog(this.getUIContext().getHostContext() as common.UIAbilityContext);
      return;
    }
    pushIndexPage(this.pageInfo, item.target);
  }

  private removeNotice(item: IndexNotice): void {
    NoticeStore.resolve(item);
    this.refreshNotifications();
  }

  private clearNotices(): void {
    NoticeStore.clear();
    this.refreshNotifications();
  }

  private requestAutoSync(): void {
    // 总开关默认关闭：未开启时不发起任何自动更新请求
    if (!UnifiedPreferences.getBoolSync(AUTO_SYNC_ENABLED_KEY, false)) {
      return;
    }
    // 首次启动由《用户协议》页面接管，不在本次冷启动触发
    if (UnifiedPreferences.getBoolSync('InitialLaunch', true)) {
      return;
    }
    // FaultOccurred 在进入后台/进程结束时置 false：启动后立刻切走时不发起请求
    if (!UnifiedPreferences.getBoolSync('FaultOccurred', false)) {
      return;
    }
    // 所有来源都未到更新间隔时不创建会话
    if (!AutoSyncManager.hasDueSource()) {
      return;
    }
    AutoSyncManager.runNow('coldStart').then(() => {
      this.refreshNotifications();
    }).catch((err: Error) => {
      console.error(`AutoSync ERROR: [${err.name}] ${err.message}`);
      this.refreshNotifications();
    });
  }

  aboutToAppear(): void { // 仅在 app 启动时执行
    // 保存 hostContext
    initHostContext(this.getUIContext().getHostContext() as common.UIAbilityContext);
    // 自动更新写库后刷新首页课程、考试与待办
    this.autoSyncListener = (_sourceId: string): void => {
      this.refreshInfo();
      this.refreshTodo();
      if (_sourceId === 'secondClass') {
        this.refreshSecondClass();
      }
      this.refreshNotifications();
    };
    hostContext().eventHub.on(AUTO_SYNC_UPDATED_EVENT, this.autoSyncListener);
    // 详情页确认命中项或设置页切换提醒后，重算提示条与角标
    this.secondClassListener = (): void => {
      this.refreshSecondClass();
    };
    hostContext().eventHub.on(SECOND_CLASS_REMIND_UPDATED_EVENT, this.secondClassListener);
    // 快捷方式跳转
    this.navigationListener = (path: string): void => {
      let paths = this.pageInfo.getAllPathName();
      if (paths.slice().pop() === path) {
        return;
      }
      this.pageInfo.pushPath({ name: path }, false);
    };
    hostContext().eventHub.on('navigation', this.navigationListener);
    // 刷新点击次数显示
    FunctionOrder.refreshFunc();
    this.copyMostUsedFunc = FunctionOrder.mostUsedFunc;
    // 获取课表与待办
    ScheduleSources.initSchedulePre();
    this.refreshInfo();
    hostContext().eventHub.on(CANVAS_STORE_UPDATED_EVENT, () => {
      this.refreshCanvasSummary();
      huaweiCloudVault.syncIfEnabled();
    });
    this.refreshTodo();
    // 初始化导航模式偏好（热更新时经AppStorage('adaptSplit')同步到.mode()）
    this.adaptSplit = UnifiedPreferences.getNumberSync('AdaptSplit', NavigationMode.Auto);
    // 初始化背景
    BackgroundImage.init(hostContext());
    this.avatar = BackgroundImage.avatar;
    // 初始化日历
    WriteCalendar.initializeCalendar(this.getUIContext());
    // 首次启动提示
    if (UnifiedPreferences.getBoolSync('InitialLaunch', true)) {
      this.getUIContext().getRouter().pushUrl({ url: 'pages/Declaration' })
        .catch((err: Error) => { console.error(`Router ERROR: [${err.name}] ${err.message}`) });
    } else if (UnifiedPreferences.getSync('AppVersion') !== currentAppVersion) {
      this.getUIContext().getRouter().pushUrl({ url: 'pages/UpdateLog' })
        .catch((err: Error) => { console.error(`Router ERROR: [${err.name}] ${err.message}`) });
    }
    this.scheduleAutoSync();
    this.scheduleSecondClass();
    this.scheduleUpdateCheck();
  }

  aboutToDisappear(): void {
    this.clearAutoRefreshTimers();
    if (this.autoSyncTimer !== -1) {
      clearTimeout(this.autoSyncTimer);
      this.autoSyncTimer = -1;
    }
    if (this.secondClassTimer !== -1) {
      clearTimeout(this.secondClassTimer);
      this.secondClassTimer = -1;
    }
    if (this.updateCheckTimer !== -1) {
      clearTimeout(this.updateCheckTimer);
      this.updateCheckTimer = -1;
    }
    const listener = this.autoSyncListener;
    if (listener !== null) {
      hostContext().eventHub.off(AUTO_SYNC_UPDATED_EVENT, listener);
      this.autoSyncListener = null;
    }
    const secondClassListener = this.secondClassListener;
    if (secondClassListener !== null) {
      hostContext().eventHub.off(SECOND_CLASS_REMIND_UPDATED_EVENT, secondClassListener);
      this.secondClassListener = null;
    }
    const navListener = this.navigationListener;
    if (navListener !== null) {
      hostContext().eventHub.off('navigation', navListener);
      this.navigationListener = null;
    }
  }

  /**
   * 全局资源: 功能
   */
  @State currentListIndex: number = 0;
  private scrollerForList: Scroller = new Scroller();
  private scrollerForTitle: Scroller = new Scroller();

  @Builder listBuilder() {
    Row({ space: 6 }) {
      ForEach(LINK, (item: LinkSet, index: number) => {
        Row() {
          Text(item.title)
            .fontColor(this.currentListIndex === index ? Color.White : $r('app.color.normal_text'))
            .fontSize('12.5fp')
            .fontWeight(this.currentListIndex === index ? FontWeight.Bold : FontWeight.Medium)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .constraintSize({ minHeight: 34 })
        .padding({ top: 7, bottom: 7, left: 6, right: 6 })
        .justifyContent(FlexAlign.Center)
        .borderRadius(17)
        .backgroundColor(this.currentListIndex === index ? Color.Transparent : BackgroundImage.cardBgColor)
        .backgroundBlurStyle(this.currentListIndex === index ? undefined : BackgroundImage.cardBlurStyle)
        .border({
          width: this.currentListIndex === index ? 0 : BackgroundImage.cardBorderWidth,
          color: BackgroundImage.cardBorderColor
        })
        .linearGradient(this.currentListIndex === index ? {
          angle: 90,
          colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
        } : undefined)
        .shadow(this.currentListIndex === index ? ShadowStyle.OUTER_DEFAULT_XS : undefined)
        .onClick(() => {
          this.scrollerForList.scrollToIndex(index, true);
          this.currentListIndex = index;
        })
      }, (item: LinkSet, index: number) => `tab_${index}_${JSON.stringify(item.title)}`)
    }
    .width('100%')
    .padding({ left: '12vp', right: '12vp', top: '4vp', bottom: '8vp' })
  }

  @State copyMostUsedFunc: MultiLink[] = FunctionOrder.mostUsedFunc;

  /**
   * 全局资源: 功能搜索
   * 拼音与别名字段定义在 constants/Links.ets 的 MultiLink（pinyin / alias），数据待补充
   */
  @State searchText: string = '';
  @State searchResults: SearchResultItem[] = [];
  @State functionSearchMode: boolean = false; // 功能页标题栏：false 展示分类栏，true 展示搜索框

  /**
   * 功能页标题栏底部区域：默认分类栏，点标题栏按钮切换为搜索框
   */
  @Builder functionTitleArea() {
    if (this.functionSearchMode) {
      Column() {
        Search({ value: this.searchText, placeholder: $r('app.string.search_function_placeholder') })
          .id('functionSearch')
          .width('100%')
          .height(40)
          .borderRadius(20)
          .backgroundColor(BackgroundImage.cardBgColor)
          .backgroundBlurStyle(BackgroundImage.cardBlurStyle)
          .onChange((value: string) => {
            this.searchText = value;
            this.searchResults = doSearch(value);
          })
      }
      .height('59vp')
      .padding({ left: '10vp', right: '10vp' })
      .justifyContent(FlexAlign.Center)
    } else {
      this.listBuilder()
    }
  }

  private toggleFunctionSearch(): void {
    this.functionSearchMode = !this.functionSearchMode;
    if (this.functionSearchMode) {
      this.scrollerForList.scrollEdge(Edge.Top);
      setTimeout((): void => {
        this.getUIContext().getFocusController().requestFocus('functionSearch');
      }, 50);
    } else {
      this.exitFunctionSearch();
    }
  }

  private exitFunctionSearch(): void {
    if (this.functionSearchMode) {
      this.scrollerForList.scrollEdge(Edge.Top);
    }
    this.functionSearchMode = false;
    this.searchText = '';
    this.searchResults = [];
  }

  private settingTrailingHint(id: number): string {
    if (id === SettingId.CanvasAccounts) {
      if (this.canvasAccountCount === 0) {
        return '去添加';
      }
      return `已选 ${this.canvasSelectedCount}/${this.canvasAccountCount}`;
    }
    if (id === SettingId.About) {
      return currentIteration;
    }
    return '';
  }

  /**
   * 全局资源: 设置
   */
  @Builder settingCell(item: ItemData) {
    Row() {
      Row() {
        Image(item.img)
          .height('22vp')
          .width('22vp')
          .objectFit(ImageFit.Contain)
          .margin({ left: '16vp', right: '12vp' })
          .draggable(false)
        Text(item.title)
          .fontSize('15.5fp')
          .fontColor($r('app.color.normal_text'))
      }
      .layoutWeight(1)

      if (item.others === undefined) {
        Row({ space: 6 }) {
          if (this.settingTrailingHint(item.id) !== '') {
            Text(this.settingTrailingHint(item.id))
              .fontSize('12.5fp')
              .fontColor($r('app.color.transparent_text'))
          }
          Image($r('app.media.right_arrow'))
            .width('12vp')
            .height('12vp')
            .opacity(0.65)
            .draggable(false)
        }
        .alignItems(VerticalAlign.Center)
      } else if (item.id === SettingId.ShowRecentCourse) {
        Toggle({ type: ToggleType.Switch, isOn: $$this.showRecentCourse })
          .selectedColor(BackgroundImage.switchColor)
          .onChange((value: boolean) => this.saveToggle(SettingId.ShowRecentCourse, value));
      } else if (item.id === SettingId.ShowExamDetail) {
        Toggle({ type: ToggleType.Switch, isOn: $$this.showExamDetail })
          .selectedColor(BackgroundImage.switchColor)
          .onChange((value: boolean) => this.saveToggle(SettingId.ShowExamDetail, value));
      } else if (item.id === SettingId.ShowTodo) {
        Toggle({ type: ToggleType.Switch, isOn: $$this.showTodo })
          .selectedColor(BackgroundImage.switchColor)
          .onChange((value: boolean) => this.saveToggle(SettingId.ShowTodo, value));
      } else if (item.id === SettingId.ShowCanvasSignIn) {
        Toggle({ type: ToggleType.Switch, isOn: $$this.showCanvasSignIn })
          .selectedColor(BackgroundImage.switchColor)
          .onChange((value: boolean) => this.saveToggle(SettingId.ShowCanvasSignIn, value));
      } else if (item.id === SettingId.ShowSecondClass) {
        Toggle({ type: ToggleType.Switch, isOn: $$this.showSecondClass })
          .selectedColor(BackgroundImage.switchColor)
          .onChange((value: boolean) => {
            this.saveToggle(SettingId.ShowSecondClass, value);
            this.refreshSecondClass();
          });
      } else if (item.id === SettingId.WebBackPress) {
        Toggle({ type: ToggleType.Switch, isOn: $$this.webBackPress })
          .selectedColor(BackgroundImage.switchColor)
          .onChange((value: boolean) => this.saveToggle(SettingId.WebBackPress, value));
      }
    }
    .justifyContent(FlexAlign.SpaceBetween)
    .width('100%')
    .padding({
      left: '6vp',
      right: '18vp'
    })
  }

  private saveToggle(id: SettingId, value: boolean) {
    const config = toggleConfigOf(id);
    if (config !== undefined) {
      UnifiedPreferences.putSync(config.prefKey, value);
    }
  }

  /*
   * 常用功能
   */
  @State termState: number = 0; // 0：未开始，1：进行中，2: 进行中但今天无课程，3: 进行中但今天的课都上完了，4：已结束
  private currentWeek: number = 1;
  private todayBeginTime: number = 0;
  refreshInfo() {
    console.log('test!!!')
    this.currentTime = new Date();
    const termStartTime: number = ScheduleManager.semesters[ScheduleManager.defaultSemester].beginTime;
    this.todayBeginTime = new Date(this.currentTime).setHours(0, 0, 0, 0);
    if (this.currentTime.getTime() < termStartTime) {
      this.termState = 0;
      this.currentWeek = 1;
      this.todayCourse = [];
      this.tomorrowCourse = [];
    } else if (this.currentTime.getTime() > termStartTime + ScheduleManager.semesters[ScheduleManager.defaultSemester].totalWeekNum * millisecondsPerWeek) {
      this.termState = 4;
      this.currentWeek = 1;
      this.todayCourse = [];
      this.tomorrowCourse = [];
    } else {
      this.currentWeek = Math.ceil((this.currentTime.getTime() - termStartTime) / millisecondsPerWeek);
      this.todayCourse = ScheduleManager.getDefaultClassByDay(this.currentWeek, this.currentTime.getDay(), true);
      this.tomorrowCourse = ScheduleManager.getDefaultClassByDay(this.currentWeek + (this.currentTime.getDay() === 6 ? 1 : 0), (this.currentTime.getDay() + 1) % 7, true);
      if (this.todayCourse.length === 0)
        this.termState = 2;
      else if (this.currentTime.getTime() > this.todayBeginTime + ScheduleSources.commonClassStamp[this.todayCourse[this.todayCourse.length - 1].timeSpan[this.todayCourse[this.todayCourse.length - 1].timeSpan.length - 1]][1])
        this.termState = 3;
      else
        this.termState = 1;
    }

    examManager.readStoredExam();
    this.exams = examManager.allExamInfo.filter(item => this.currentTime.getTime() <= item.endTimeStamp);
  }

  /**
   * 刷新首页待办事项。独立于 refreshInfo，不随每分钟自动刷新，
   * 仅在页面显示、返回首页以及用户手动点击刷新按钮时调用。
   */
  @State todoList: IndexedTodoItem[] = [];
  refreshTodo(): void {
    const list = filterItems((item: TodoItem): boolean => !item.done && !item.submitted);
    list.sort((a: IndexedTodoItem, b: IndexedTodoItem): number =>
      getEffectiveTime(a.item) - getEffectiveTime(b.item));
    this.todoList = list;
  }

  showMessage(message: string | ResourceStr, duration?: number) {
    try {
      this.getUIContext().getPromptAction().showToast({
        message: message,
        duration: duration
      });
    } catch (error) {
      console.error(`ShowToast ERROR: [${error.name}] ${error.message}`);
    }
  }

  /*
   * 日历权限相关
   */

  private todayOverviewSubtitle(): string {
    const d = this.currentTime;
    const weekDays: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
    const datePart = `${d.getMonth() + 1}月${d.getDate()}日 ${weekDays[d.getDay()]}`;
    if (this.termState >= 1 && this.termState <= 3) {
      return `${datePart} · 第 ${this.currentWeek} 周`;
    }
    if (this.termState === 0) {
      return `${datePart} · 假期中`;
    }
    return datePart;
  }

  private examDaysLeft(beginTs: number): number {
    return Math.max(0, tools.formatTimeDiff(this.currentTime.getTime(), beginTs, 0));
  }

  private examUrgencyColor(beginTs: number): ResourceColor {
    const days = this.examDaysLeft(beginTs);
    if (days <= 3) {
      return $r('app.color.red');
    }
    if (days <= 7) {
      return '#D97706';
    }
    return BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor;
  }

  private examUrgencyBg(beginTs: number): string {
    const days = this.examDaysLeft(beginTs);
    if (days <= 3) {
      return BackgroundImage.darkMode ? '#2AE11D48' : '#14E11D48';
    }
    if (days <= 7) {
      return BackgroundImage.darkMode ? '#2AD97706' : '#16F59E0B';
    }
    return BackgroundImage.darkMode ? '#2460A5FA' : '#120B4EA2';
  }

  private toggleHomeTodoDone(entry: IndexedTodoItem): void {
    const nextItem: TodoItem = {
      type: entry.item.type,
      text: entry.item.text,
      description: entry.item.description,
      course: entry.item.course,
      beginTime: entry.item.beginTime,
      endTime: entry.item.endTime,
      ddl: entry.item.ddl,
      done: true,
      submitted: entry.item.submitted,
      channels: entry.item.channels,
      priority: entry.item.priority,
      imagePaths: entry.item.imagePaths
    };
    updateItem(entry.index, nextItem);
    this.refreshTodo();
    this.showMessage(`已完成「${tools.truncateString(entry.item.text, 14)}」`, 1500);
  }

  private settingsGroupTitle(groupIndex: number): string {
    const titles: string[] = ['外观与显示', '日程与浏览', '数据与关于'];
    return groupIndex < titles.length ? titles[groupIndex] : '';
  }

  private applyQuickColorMode(mode: number): void {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      ctx.getApplicationContext().setColorMode(mode);
      UnifiedPreferences.putSync('ColorMode', mode);
      BackgroundImage.colorMode = mode;
      BackgroundImage.syncDarkMode(ctx);
      const label = mode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK
        ? '深色模式'
        : (mode === ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT ? '浅色模式' : '跟随系统');
      this.showMessage(`已切换为${label}`, 1200);
    } catch (e) {
      console.error(`applyQuickColorMode failed: ${JSON.stringify(e)}`);
    }
  }

  private async exportLocalBackup(): Promise<void> {
    if (this.backupBusy) {
      return;
    }
    this.backupBusy = true;
    try {
      const outcome = await exportArchive(hostContext(), DATA_MODULES);
      if (outcome.status === ArchiveStatus.Success) {
        this.showMessage(`备份导出成功（含 ${outcome.modules.length} 个模块）`, 2200);
      } else if (outcome.status === ArchiveStatus.Failed) {
        this.showMessage(`导出失败：${outcome.detail || '请重试'}`, 2400);
      }
    } finally {
      this.backupBusy = false;
    }
  }

  private async importLocalBackup(): Promise<void> {
    if (this.backupBusy) {
      return;
    }
    this.backupBusy = true;
    try {
      const outcome = await importArchive(hostContext());
      if (outcome.status === ArchiveStatus.Success) {
        ScheduleManager.init();
        examManager.readStoredExam();
        this.refreshInfo();
        this.refreshTodo();
        this.showMessage(`已恢复 ${outcome.modules.length} 个模块数据`, 2200);
        this.showBackupSheet = false;
      } else if (outcome.status === ArchiveStatus.Failed) {
        this.showMessage(`恢复失败：${outcome.detail || '备份文件无效'}`, 2400);
      }
    } finally {
      this.backupBusy = false;
    }
  }

  private bellPeriodIndices(): number[] {
    return [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
  }

  private currentDayMs(): number {
    const now = this.currentTime;
    return ((now.getHours() * 60 + now.getMinutes()) * 60 + now.getSeconds()) * 1000;
  }

  private bellPeriodStatus(period: number): string {
    const dayMs = this.currentDayMs();
    const stamp = ScheduleSources.commonClassStamp[period];
    if (!stamp) {
      return '';
    }
    if (dayMs >= stamp[0] && dayMs <= stamp[1]) {
      return '上课中';
    }
    for (let p = 1; p <= ScheduleSources.PERIOD_COUNT; p++) {
      const s = ScheduleSources.commonClassStamp[p];
      if (s && dayMs < s[0]) {
        return p === period ? '下一节' : '';
      }
    }
    return '';
  }

  private bellPeriodSection(period: number): string {
    if (period <= 4) {
      return '上午';
    }
    if (period <= 9) {
      return '下午';
    }
    return '晚上';
  }

  private semesterProgressPercent(): number {
    if (ScheduleManager.semesters.length === 0) {
      return 0;
    }
    const sem = ScheduleManager.semesters[Math.max(0, Math.min(ScheduleManager.defaultSemester, ScheduleManager.semesters.length - 1))];
    const totalWeeks = Math.max(1, sem.totalWeekNum || 18);
    if (this.termState === 0) {
      return 0;
    }
    if (this.termState > 3) {
      return 100;
    }
    return Math.max(0, Math.min(100, Math.round((this.currentWeek / totalWeeks) * 100)));
  }

  private semesterProgressLabel(): string {
    if (ScheduleManager.semesters.length === 0) {
      return '尚未配置默认学期';
    }
    const sem = ScheduleManager.semesters[Math.max(0, Math.min(ScheduleManager.defaultSemester, ScheduleManager.semesters.length - 1))];
    const totalWeeks = Math.max(1, sem.totalWeekNum || 18);
    if (this.termState === 0) {
      return `${sem.name} · 尚未开学`;
    }
    if (this.termState > 3) {
      return `${sem.name} · 本学期已结束`;
    }
    const endTs = sem.beginTime + totalWeeks * millisecondsPerWeek;
    const daysLeft = Math.max(0, Math.ceil((endTs - this.currentTime.getTime()) / (24 * 60 * 60 * 1000)));
    return `${sem.name} · 第 ${this.currentWeek}/${totalWeeks} 周 · 距结课约 ${daysLeft} 天`;
  }

  @Builder
  bellScheduleSheet() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text('同济作息时间表')
            .fontSize(19)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.normal_text'))
          Text('12 节次 · 四平 / 嘉定校区通用')
            .fontSize(12)
            .fontColor($r('app.color.transparent_text'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          Image($r('app.media.close'))
            .width(18)
            .height(18)
            .draggable(false)
        }
        .width(34)
        .height(34)
        .onClick(() => {
          this.showBellSchedule = false;
        })
      }
      .width('100%')
      .padding({ left: 18, right: 16, top: 18 })

      // 学期进度卡
      Column({ space: 8 }) {
        Row() {
          Text(this.semesterProgressLabel())
            .fontSize(12.5)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.normal_text'))
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`${this.semesterProgressPercent()}%`)
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor)
        }
        .width('100%')

        Progress({ value: this.semesterProgressPercent(), total: 100, type: ProgressType.Linear })
          .width('100%')
          .height(6)
          .color(BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor)
          .backgroundColor(BackgroundImage.darkMode ? '#24FFFFFF' : '#160B4EA2')
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 12, bottom: 12 })
      .borderRadius(16)
      .backgroundColor(BackgroundImage.cardBgColor)
      .margin({ left: 16, right: 16 })

      // 12 节次作息列表
      List({ space: 6 }) {
        ForEach(this.bellPeriodIndices(), (period: number) => {
          ListItem() {
            Row({ space: 10 }) {
              Text(`第 ${period} 节`)
                .fontSize(13.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.bellPeriodStatus(period) !== ''
                  ? (BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor)
                  : $r('app.color.normal_text'))
                .width(56)

              Text(this.bellPeriodSection(period))
                .fontSize(11)
                .fontColor($r('app.color.transparent_text'))
                .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                .borderRadius(7)
                .backgroundColor(BackgroundImage.subtleBgColor)

              Text(`${ScheduleSources.commonClassTime[period][0]} - ${ScheduleSources.commonClassTime[period][1]}`)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.normal_text'))
                .fontFeature('"tnum" on')
                .layoutWeight(1)

              if (this.bellPeriodStatus(period) !== '') {
                Text(this.bellPeriodStatus(period))
                  .fontSize(11)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                  .borderRadius(9)
                  .backgroundColor(this.bellPeriodStatus(period) === '上课中' ? '#16A34A' : '#0B4EA2')
              }
            }
            .width('100%')
            .padding({ left: 14, right: 14, top: 10, bottom: 10 })
            .borderRadius(14)
            .backgroundColor(this.bellPeriodStatus(period) !== ''
              ? (BackgroundImage.darkMode ? '#2260A5FA' : '#120B4EA2')
              : BackgroundImage.cardBgColor)
          }
        }, (period: number) => `bell_${period}`)
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 16, right: 16 })
      .contentEndOffset(20)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
  }

  /** 首页卡片现代头部：左侧同济蓝竖条 + 左对齐标题 + 计数徽章 + 轻巧右箭头 */
  @Builder
  cardHeader(title: ResourceStr, onTap: () => void, onRefresh?: () => void, refreshVisible: boolean = true,
    badgeCount: number = 0) {
    Row({ space: 8 }) {
      Column()
        .width(3.5)
        .height(15)
        .borderRadius(2)
        .backgroundColor(BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor)

      Text(title)
        .textAlign(TextAlign.Start)
        .layoutWeight(1)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.normal_text'))

      if (badgeCount > 0) {
        Text(badgeCount > 99 ? '99+' : badgeCount.toString())
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .backgroundColor($r('app.color.red'))
          .borderRadius(9)
          .padding({ left: 7, right: 7, top: 1.5, bottom: 1.5 })
      }

      if (onRefresh !== undefined && refreshVisible) {
        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          Image($r('app.media.refresh'))
            .height(16)
            .width(16)
            .draggable(false)
        }
        .height(30)
        .width(30)
        .onClick(() => onRefresh())
      }

      Image($r('app.media.chevron_right'))
        .height(16)
        .width(16)
        .opacity(0.45)
        .objectFit(ImageFit.Contain)
        .draggable(false)
    }
    .width('100%')
    .padding({ left: 16, right: 14, top: 14, bottom: 12 })
    .alignItems(VerticalAlign.Center)
    .stateStyles({
      normal: { .backgroundColor(Color.Transparent) },
      clicked: { .backgroundColor($r('app.color.press_background')) }
    })
    .onClick(() => onTap())
  }

  /** 紧凑现代空状态：清晰文案 + 直达操作按钮，减少大块留白 */
  @Builder
  compactEmptyState(title: ResourceStr, actionLabel: string, onAction: () => void) {
    Row({ space: 10 }) {
      Text(title)
        .fontSize(13.5)
        .fontColor($r('app.color.transparent_text'))
        .layoutWeight(1)
        .maxLines(2)

      if (actionLabel !== '') {
        Text(actionLabel)
          .fontSize(12.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .borderRadius(14)
          .backgroundColor(BackgroundImage.darkMode ? '#2260A5FA' : '#120B4EA2')
          .onClick(() => onAction())
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 16 })
    .alignItems(VerticalAlign.Center)
  }

  /** 首页顶部「今日概览」快捷四联入口 */
  @Builder
  homeQuickHub() {
    CardContainer() {
      Column({ space: 10 }) {
        Row({ space: 8 }) {
          Text(this.todayOverviewSubtitle())
            .fontSize(12.5)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.transparent_text'))
            .layoutWeight(1)

          Text('作息表 ›')
            .fontSize(11.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor)
            .padding({ left: 9, right: 9, top: 3, bottom: 3 })
            .borderRadius(9)
            .backgroundColor(BackgroundImage.darkMode ? '#2260A5FA' : '#120B4EA2')
        }
        .width('100%')
        .onClick(() => {
          this.currentTime = new Date();
          this.showBellSchedule = true;
        })
        .bindSheet($$this.showBellSchedule, this.bellScheduleSheet(), {
          detents: [SheetSize.MEDIUM, SheetSize.LARGE],
          preferType: SheetType.CENTER,
          showClose: false,
          backgroundColor: Color.Transparent,
          blurStyle: BlurStyle.Regular
        })

        Row({ space: 8 }) {
          this.quickMetricTile(
            '今日课程',
            this.termState >= 1 && this.termState <= 3 ? `${this.todayCourse.length} 节` : '假期',
            BackgroundImage.darkMode ? '#60A5FA' : '#0B4EA2',
            (): void => {
              pushIndexPage(this.pageInfo, 'Schedule',
                UnifiedPreferences.getNumberSync('GridHeight', px2vp(this.windowRect.height) - 75));
            }
          )
          this.quickMetricTile(
            '待考',
            `${this.exams.length} 场`,
            this.exams.length > 0 && this.examDaysLeft(this.exams[0].beginTimeStamp) <= 7 ? '#D97706' : (BackgroundImage.darkMode ? '#818CF8' : '#4F46E5'),
            (): void => {
              pushIndexPage(this.pageInfo, 'ExamDetail');
            }
          )
          this.quickMetricTile(
            '待办',
            `${this.todoList.length} 项`,
            this.todoList.length > 0 ? '#16A34A' : (BackgroundImage.darkMode ? '#94A3B8' : '#64748B'),
            (): void => {
              pushIndexPage(this.pageInfo, 'Todo');
            }
          )
          this.quickMetricTile(
            '扫码签到',
            this.canvasSelectedCount > 0 ? `${this.canvasSelectedCount} 人` : '去配置',
            BackgroundImage.darkMode ? '#38BDF8' : '#0284C7',
            (): void => {
              this.quickCanvasQrScan();
            }
          )
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 12, bottom: 14 })
    }
  }

  @Builder
  quickMetricTile(label: string, value: string, valueColor: ResourceColor, onTap: () => void) {
    Column({ space: 4 }) {
      Text(value)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(valueColor)
        .maxLines(1)
      Text(label)
        .fontSize(11)
        .fontColor($r('app.color.transparent_text'))
        .maxLines(1)
    }
    .layoutWeight(1)
    .padding({ top: 10, bottom: 10, left: 4, right: 4 })
    .borderRadius(14)
    .backgroundColor(BackgroundImage.innerCardBgColor)
    .stateStyles({
      normal: { .opacity(1) },
      clicked: { .opacity(0.72) }
    })
    .onClick(() => onTap())
  }

  /**
   * 标题栏通知面板：第二课堂命中提醒与自动更新失败共用
   */
  @Builder
  notificationSheet() {
    Column() {
      Row({ space: 6 }) {
        Column() {
          Text('通知')
            .fontWeight(FontWeight.Bold)
            .fontSize(20)
            .width('100%')
          Text('此处展示第二课堂与自动更新相关提醒')
            .fontSize(12)
            .width('100%')
        }
        .layoutWeight(1)
        .margin({ left: 8 })

        if (this.notifications.length > 0) {
          Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
            Image($r('app.media.clean'))
              .height(24)
              .width(24)
          }
          .width(42)
          .height(42)
          .onClick(() => this.clearNotices())
        }

        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          Image($r('app.media.close'))
            .height(24)
            .width(24)
            .draggable(false)
        }
        .width(42)
        .height(42)
        .onClick(() => {
          this.showNotifications = false;
        })
      }
      .margin({ bottom: 5 })

      Column({ space: 10 }) {
        if (this.notifications.length === 0) {
          Image($r('app.media.roll_bell'))
            .height(140)
            .draggable(false)
            .margin({ top: 20, bottom: 4 })
          Text('暂无新通知')
            .width('100%')
            .textAlign(TextAlign.Center)
        } else {
          ForEach(this.notifications, (item: IndexNotice) => {
            CardContainer() {
              Row({ space: 10 }) {
                Column({ space: 4 }) {
                  Text(item.title)
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.normal_text'))
                    .width('100%')

                  Text(item.detail)
                    .fontSize(13)
                    .fontColor($r('app.color.transparent_text'))
                    .width('100%')
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })

                  if (item.meta !== '') {
                    Text(item.meta)
                      .fontSize(11)
                      .fontColor($r('app.color.transparent_text'))
                      .width('100%')
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
                  Image($r('app.media.trash_red'))
                    .height(22)
                    .width(22)
                }
                .height(40)
                .width(40)
                .onClick(() => this.removeNotice(item))
              }
              .width('100%')
              .padding(12)
              .stateStyles({
                normal: { .backgroundColor(Color.Transparent) },
                clicked: { .backgroundColor($r('app.color.press_background')) }
              })
              .onClick(() => this.openNotice(item))
            }
          }, (item: IndexNotice) => `${item.key}|${item.fingerprint}|${item.at}`)
        }
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 16, bottom: 24 })
  }

  /** 首页右上角快捷设置面板：自由开关首页 4 大卡片显示 */
  @Builder homeSettingsSheet() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Text('首页卡片设置')
          .fontWeight(FontWeight.Bold)
          .fontSize(22)
          .fontColor($r('app.color.normal_text'))
          .layoutWeight(1)
          .margin({ left: 4 })

        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          Image($r('app.media.close'))
            .height(22)
            .width(22)
            .draggable(false)
        }
        .width(40)
        .height(40)
        .onClick(() => {
          this.showHomeSettings = false;
        })
      }
      .width('100%')

      Column() {
        Row({ space: 12 }) {
          Image($r('app.media.list_square_bill'))
            .width(22)
            .height(22)
          Text($r('app.string.show_schedule_on_start_page'))
            .fontSize(15)
            .fontColor($r('app.color.normal_text'))
            .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: $$this.showRecentCourse })
            .selectedColor(BackgroundImage.switchColor)
            .onChange((value: boolean) => this.saveToggle(SettingId.ShowRecentCourse, value))
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 13, bottom: 13 })

        Divider().color($r('app.color.grid_border')).margin({ left: 16, right: 16 })

        Row({ space: 12 }) {
          Image($r('app.media.doc_plaintext_and_pencil'))
            .width(22)
            .height(22)
          Text($r('app.string.show_exam_info_on_start_page'))
            .fontSize(15)
            .fontColor($r('app.color.normal_text'))
            .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: $$this.showExamDetail })
            .selectedColor(BackgroundImage.switchColor)
            .onChange((value: boolean) => this.saveToggle(SettingId.ShowExamDetail, value))
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 13, bottom: 13 })

        Divider().color($r('app.color.grid_border')).margin({ left: 16, right: 16 })

        Row({ space: 12 }) {
          Image($r('app.media.checkmark_clipboard'))
            .width(22)
            .height(22)
          Text($r('app.string.show_todo_on_start_page'))
            .fontSize(15)
            .fontColor($r('app.color.normal_text'))
            .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: $$this.showTodo })
            .selectedColor(BackgroundImage.switchColor)
            .onChange((value: boolean) => this.saveToggle(SettingId.ShowTodo, value))
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 13, bottom: 13 })

        Divider().color($r('app.color.grid_border')).margin({ left: 16, right: 16 })

        Row({ space: 12 }) {
          Image($r('app.media.bbJiaoXuePingTai'))
            .width(22)
            .height(22)
          Text($r('app.string.show_canvas_on_start_page'))
            .fontSize(15)
            .fontColor($r('app.color.normal_text'))
            .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: $$this.showCanvasSignIn })
            .selectedColor(BackgroundImage.switchColor)
            .onChange((value: boolean) => this.saveToggle(SettingId.ShowCanvasSignIn, value))
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 13, bottom: 13 })
      }
      .width('100%')
      .borderRadius(20)
      .backgroundColor($r('app.color.grid_background'))
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 16, bottom: 28 })
  }

  /**
   * 页面: 首页
   */
  @Builder pageStart() {
    List({ space: 12 }) {
      // 顶部今日概览与四联快捷直达条
      ListItem() {
        this.homeQuickHub()
      }
      .width('100%')

      // Canvas 课堂批量签到快捷卡片
      if (this.showCanvasSignIn) {
        ListItem() {
          CardContainer() {
            Column({ space: 10 }) {
              this.cardHeader($r('app.string.CanvasSignIn'), (): void => {
                pushIndexPage(this.pageInfo, 'CanvasSignIn');
              })

              Column({ space: 10 }) {
                Row({ space: 8 }) {
                  Column({ space: 3 }) {
                    Text(`已选 ${this.canvasSelectedCount} / 共 ${this.canvasAccountCount} 个账号`)
                      .fontSize(14.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.normal_text'))
                    Text(this.canvasLastSummary)
                      .fontSize(12)
                      .fontColor($r('app.color.transparent_text'))
                      .maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text(this.canvasSelectedCount > 0 ? '已就绪' : '待配置')
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.canvasSelectedCount > 0 ? $r('app.color.green') : $r('app.color.transparent_text'))
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                    .borderRadius(9)
                    .backgroundColor(this.canvasSelectedCount > 0
                      ? (BackgroundImage.darkMode ? '#244ADE80' : '#1616A34A')
                      : BackgroundImage.innerCardBgColor)
                }
                .width('100%')

                Row({ space: 10 }) {
                  Button('账号与分组')
                    .buttonStyle(ButtonStyleMode.NORMAL)
                    .fontSize(13.5)
                    .height(38)
                    .layoutWeight(1)
                    .borderRadius(19)
                    .onClick(() => {
                      pushIndexPage(this.pageInfo, 'CanvasSignIn');
                    })

                  Button(this.canvasSelectedCount > 0 ? `一键扫码签到 (${this.canvasSelectedCount})` : '去添加账号')
                    .fontSize(13.5)
                    .fontWeight(FontWeight.Medium)
                    .height(38)
                    .layoutWeight(1.35)
                    .fontColor(Color.White)
                    .backgroundColor(Color.Transparent)
                    .linearGradient({
                      angle: 90,
                      colors: [['#2078F0', 0.0], ['#0B4EA2', 1.0]]
                    })
                    .borderRadius(19)
                    .onClick(() => {
                      this.quickCanvasQrScan();
                    })
                }
                .width('100%')
              }
              .width('100%')
              .padding({ left: 16, right: 16, bottom: 16 })
            }
            .width('100%')
          }
        }
        .width('100%');
      }

      // 今明两日课程卡片（在首页设置中关闭后彻底隐藏）
      if (this.showRecentCourse) {
        ListItem() {
          CardContainer() {
            Column() {
              this.cardHeader($r('app.string.local_schedule'), (): void => {
                pushIndexPage(this.pageInfo, 'Schedule',
                  UnifiedPreferences.getNumberSync('GridHeight', px2vp(this.windowRect.height) - 75));
              })

              Divider().color($r('app.color.grid_border')).margin({ left: 16, right: 16 });

              if (this.termState === 0) {
                this.compactEmptyState($r('app.string.no_class_term_not_start'), '查看课表', (): void => {
                  pushIndexPage(this.pageInfo, 'Schedule',
                    UnifiedPreferences.getNumberSync('GridHeight', px2vp(this.windowRect.height) - 75));
                });
              } else if (this.termState === 2) {
                this.compactEmptyState($r('app.string.no_class_today'), '查看本周课表', (): void => {
                  pushIndexPage(this.pageInfo, 'Schedule',
                    UnifiedPreferences.getNumberSync('GridHeight', px2vp(this.windowRect.height) - 75));
                });
              } else if (this.termState === 4) {
                this.compactEmptyState($r('app.string.no_class_term_end'), '导入新学期', (): void => {
                  pushIndexPage(this.pageInfo, 'Schedule',
                    UnifiedPreferences.getNumberSync('GridHeight', px2vp(this.windowRect.height) - 75));
                });
              } else {
                Column({ space: 8 }) {
                  ForEach(this.todayCourse, (course: ScheduleSources.classAttribute) => {
                    if (this.currentTime.getTime() < this.todayBeginTime +
                      ScheduleSources.commonClassStamp[ScheduleSources.clampPeriodIndex(course.timeSpan[course.timeSpan.length - 1])][1] + 1800000) {
                      Row({ space: 12 }) {
                        Column({ space: 2 }) {
                          Text(ScheduleSources.commonClassTime[ScheduleSources.clampPeriodIndex(course.timeSpan[0])][0])
                            .fontSize(13)
                            .fontWeight(FontWeight.Bold)
                            .fontColor(BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor)
                          Text(ScheduleSources.commonClassTime[ScheduleSources.clampPeriodIndex(course.timeSpan[course.timeSpan.length - 1])][1])
                            .fontSize(11)
                            .fontColor($r('app.color.transparent_text'))
                        }
                        .width(52)
                        .padding({ top: 6, bottom: 6 })
                        .borderRadius(10)
                        .backgroundColor(BackgroundImage.innerCardBgColor)
                        .alignItems(HorizontalAlign.Center)

                        Column({ space: 4 }) {
                          Row({ space: 6 }) {
                            Text(course.name)
                              .fontSize(15)
                              .fontWeight(FontWeight.Bold)
                              .fontColor($r('app.color.normal_text'))
                              .layoutWeight(1)
                              .maxLines(1)
                              .textOverflow({ overflow: TextOverflow.Ellipsis })

                            if (this.currentTime.getTime() <
                              this.todayBeginTime + ScheduleSources.commonClassStamp[ScheduleSources.clampPeriodIndex(course.timeSpan[0])][0] &&
                              this.currentTime.getTime() >
                              this.todayBeginTime + ScheduleSources.commonClassStamp[ScheduleSources.clampPeriodIndex(course.timeSpan[0])][0] - 1800000) {
                              Text($r('app.string.class_soon',
                                Math.ceil((this.todayBeginTime +
                                  ScheduleSources.commonClassStamp[ScheduleSources.clampPeriodIndex(course.timeSpan[0])][0] - this.currentTime.getTime()) / 60000)))
                                .fontSize(11)
                                .fontWeight(FontWeight.Medium)
                                .fontColor($r('app.color.green'))
                            } else if (this.currentTime.getTime() >
                              this.todayBeginTime + ScheduleSources.commonClassStamp[ScheduleSources.clampPeriodIndex(course.timeSpan[0])][0] &&
                              this.currentTime.getTime() < this.todayBeginTime +
                              ScheduleSources.commonClassStamp[ScheduleSources.clampPeriodIndex(course.timeSpan[course.timeSpan.length - 1])][1]) {
                              Text('上课中')
                                .fontSize(11)
                                .fontWeight(FontWeight.Medium)
                                .fontColor(Color.White)
                                .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                                .borderRadius(7)
                                .backgroundColor(presetColor[0].accentColor)
                            } else if (this.currentTime.getTime() >
                              this.todayBeginTime + ScheduleSources.commonClassStamp[ScheduleSources.clampPeriodIndex(course.timeSpan[course.timeSpan.length - 1])][1]) {
                              Text($r('app.string.class_end'))
                                .fontSize(11)
                                .fontColor($r('app.color.transparent_text'))
                            }
                          }
                          .width('100%')

                          Text(`${course.location || '待定教室'}${course.teacher ? ' · ' + course.teacher : ''}`)
                            .fontSize(12.5)
                            .fontColor($r('app.color.transparent_text'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }
                        .layoutWeight(1)
                        .alignItems(HorizontalAlign.Start)
                      }
                      .width('100%')
                      .padding({ left: 16, right: 16, top: 4, bottom: 4 })
                      .alignItems(VerticalAlign.Center)
                    }
                  })

                  if (this.termState === 3) {
                    this.compactEmptyState($r('app.string.class_finish_today'), '', (): void => {});
                  }
                }
                .width('100%')
                .padding({ top: 8, bottom: 10 })
              }

              if (this.tomorrowCourse.length > 0) {
                Column({ space: 6 }) {
                  Row({ space: 8 }) {
                    Text('明日预告')
                      .fontSize(12)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor)
                    Divider().layoutWeight(1).color($r('app.color.grid_border'))
                  }
                  .width('100%')
                  .padding({ left: 16, right: 16 })

                  ForEach(this.tomorrowCourse, (course: ScheduleSources.classAttribute) => {
                    Row({ space: 10 }) {
                      Text(`${ScheduleSources.commonClassTime[ScheduleSources.clampPeriodIndex(course.timeSpan[0])][0]}`)
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.transparent_text'))
                        .width(42)
                      Text(course.name)
                        .fontSize(14)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.normal_text'))
                        .layoutWeight(1)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(course.location)
                        .fontSize(12)
                        .fontColor($r('app.color.transparent_text'))
                        .maxLines(1)
                    }
                    .width('100%')
                    .padding({ left: 16, right: 16, top: 3, bottom: 3 })
                  })
                }
                .width('100%')
                .padding({ top: 4, bottom: 14 })
              }
            }
          }
        }
        .width('100%');
      }

      // 考试信息卡片（在首页设置中关闭后彻底隐藏；最多预览前 3 场避免刷屏）
      if (this.showExamDetail) {
        ListItem() {
          CardContainer() {
            Column() {
              this.cardHeader($r('app.string.exam_detail'), (): void => {
                pushIndexPage(this.pageInfo, 'ExamDetail');
              }, undefined, false, this.exams.length)

              Divider().color($r('app.color.grid_border')).margin({ left: 16, right: 16 });

              if (this.exams.length === 0) {
                this.compactEmptyState($r('app.string.no_exam_info1'), '在线导入', (): void => {
                  pushIndexPage(this.pageInfo, 'ExamDetail');
                });
              } else {
                Column({ space: 10 }) {
                  ForEach(this.exams.slice(0, 3), (singleExam: examAttribute) => {
                    Row({ space: 12 }) {
                      Column({ space: 1 }) {
                        if (this.currentTime.getTime() < singleExam.beginTimeStamp) {
                          Text(`${this.examDaysLeft(singleExam.beginTimeStamp)}天`)
                            .fontSize(15)
                            .fontWeight(FontWeight.Bold)
                            .fontColor(this.examUrgencyColor(singleExam.beginTimeStamp))
                          Text(`${tools.formatTimeDiff(this.currentTime.getTime(), singleExam.beginTimeStamp, 1)}时`)
                            .fontSize(10.5)
                            .fontColor($r('app.color.transparent_text'))
                        } else {
                          Text('进行中')
                            .fontSize(12)
                            .fontWeight(FontWeight.Bold)
                            .fontColor($r('app.color.red'))
                        }
                      }
                      .width(56)
                      .padding({ top: 7, bottom: 7 })
                      .borderRadius(12)
                      .backgroundColor(this.examUrgencyBg(singleExam.beginTimeStamp))
                      .alignItems(HorizontalAlign.Center)

                      Column({ space: 3 }) {
                        Text(singleExam.name)
                          .fontSize(15)
                          .fontWeight(FontWeight.Bold)
                          .fontColor($r('app.color.normal_text'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .width('100%')

                        Text(`${singleExam.date}${singleExam.classroom ? ' · ' + singleExam.campus + singleExam.building + singleExam.classroom : ''}`)
                          .fontSize(12)
                          .fontColor($r('app.color.transparent_text'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .width('100%')
                      }
                      .layoutWeight(1)
                      .alignItems(HorizontalAlign.Start)
                    }
                    .width('100%')
                    .alignItems(VerticalAlign.Center)
                    .onClick(() => pushIndexPage(this.pageInfo, 'ExamDetail'))
                  })

                  if (this.exams.length > 3) {
                    Text(`查看全部 ${this.exams.length} 场考试 →`)
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor)
                      .width('100%')
                      .textAlign(TextAlign.Center)
                      .padding({ top: 4 })
                      .onClick(() => pushIndexPage(this.pageInfo, 'ExamDetail'))
                  }
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 12, bottom: 14 })
              }
            }
          }
        }
        .width('100%');
      }

      // 待办事项卡片（支持首页一键勾选完成；关闭后彻底隐藏）
      if (this.showTodo) {
        ListItem() {
          CardContainer() {
            Column() {
              this.cardHeader($r('app.string.todo_card_title'), (): void => {
                pushIndexPage(this.pageInfo, 'Todo');
              }, (): void => this.refreshTodo(), true, this.todoList.length)

              Divider().color($r('app.color.grid_border')).margin({ left: 16, right: 16 });

              if (this.todoList.length === 0) {
                this.compactEmptyState($r('app.string.no_todo_info1'), '添加 / 导入作业', (): void => {
                  pushIndexPage(this.pageInfo, 'Todo');
                });
              } else {
                Column({ space: 10 }) {
                  ForEach(this.todoList.slice(0, 5), (entry: IndexedTodoItem) => {
                    Row({ space: 10 }) {
                      Column()
                        .width(20)
                        .height(20)
                        .borderRadius(10)
                        .border({
                          width: 1.6,
                          color: BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor
                        })
                        .onClick(() => this.toggleHomeTodoDone(entry))

                      Column({ space: 3 }) {
                        Row({ space: 6 }) {
                          Text((entry.item.course ? `${entry.item.course} · ` : '') + entry.item.text)
                            .layoutWeight(1)
                            .fontSize(14.5)
                            .fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.normal_text'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })

                          if (entry.item.type === TodoType.Assignment) {
                            Text('作业')
                              .fontSize(10.5)
                              .fontWeight(FontWeight.Medium)
                              .fontColor(BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor)
                              .padding({ left: 6, right: 6, top: 1.5, bottom: 1.5 })
                              .borderRadius(6)
                              .backgroundColor(BackgroundImage.darkMode ? '#2260A5FA' : '#120B4EA2')
                          }
                        }
                        .width('100%')

                        if (todoTimeDescription(entry.item, '截止') !== '') {
                          Text(todoTimeDescription(entry.item, '截止'))
                            .fontSize(12)
                            .fontColor(getEffectiveTime(entry.item) < this.currentTime.getTime()
                              ? $r('app.color.red') : $r('app.color.transparent_text'))
                        }
                      }
                      .layoutWeight(1)
                      .alignItems(HorizontalAlign.Start)
                      .onClick(() => pushIndexPage(this.pageInfo, 'Todo'))
                    }
                    .width('100%')
                    .alignItems(VerticalAlign.Center)
                  })

                  if (this.todoList.length > 5) {
                    Text(`查看全部 ${this.todoList.length} 项待办 →`)
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(BackgroundImage.darkMode ? '#60A5FA' : presetColor[0].accentColor)
                      .width('100%')
                      .textAlign(TextAlign.Center)
                      .padding({ top: 4 })
                      .onClick(() => pushIndexPage(this.pageInfo, 'Todo'))
                  }
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 12, bottom: 14 })
              }
            }
          }
        }
        .width('100%');
      }

      if (!this.showCanvasSignIn && !this.showRecentCourse && !this.showExamDetail && !this.showTodo) {
        ListItem() {
          CardContainer() {
            this.compactEmptyState('已隐藏全部首页卡片', '恢复显示', (): void => {
              this.showHomeSettings = true;
            })
          }
        }
        .width('100%')
      }

      if (this.showSecondClass) {
        ListItem() {
          CardContainer() {
            Column() {
              this.cardHeader('第二课堂', (): void => {
                pushIndexPage(this.pageInfo, 'SecondClassPage');
              }, undefined, true, this.secondClassHitCount)

              Divider().color($r('app.color.grid_border')).margin({ left: 16, right: 16 });

              Column({ space: 6 }) {
                if (this.secondClassItems.length === 0) {
                  Text('暂无未结束的已报名活动')
                    .fontSize(14)
                    .fontColor($r('app.color.transparent_text'))
                    .width('100%')
                } else {
                  ForEach(this.secondClassItems, (item: SecondClassActivity, index: number) => {
                    Column({ space: 4 }) {
                      Text(item.title)
                        .fontSize(14.5)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.normal_text'))
                        .width('100%')
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })

                      if (item.startTime > 0) {
                        Text() {
                          Span(secondClassCountdown(item.startTime, this.currentTime.getTime()))
                            .fontColor($r('app.color.green'))
                          Span(`  ${secondClassTimeText(item.startTime)} ${item.location}`)
                            .fontColor($r('app.color.transparent_text'))
                        }
                        .width('100%')
                        .fontSize(12.5)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                    }
                    .width('100%')
                    .alignItems(HorizontalAlign.Start)

                    if (index < this.secondClassItems.length - 1) {
                      Divider().color($r('app.color.grid_border')).margin({ top: 2, bottom: 2 });
                    }
                  }, (item: SecondClassActivity) => item.id)
                }
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 10, bottom: 14 })
              .alignItems(HorizontalAlign.Start)
            }
          }
        }
        .width('100%');
      }
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .padding({ left: 12, right: 12 })
    .margin({ top: 6 })
    .contentEndOffset(118)
    .clip(false) // 不裁剪越界内容，使上滑时列表穿到标题栏下方
    .cachedCount(3, true) // 缓存移出屏幕的列表项，穿透到标题栏下方时不消失
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
  }

  /**
   * 页面: 功能
   */
  @Builder pageFunction() {
    List({ scroller: this.scrollerForList }) {
      if (this.searchText.trim() !== '') {
        // 搜索结果
        ListItem() {
          SearchResultComponent({
            searchResults: this.searchResults,
            pageInfo: this.pageInfo,
            copyMostUsedFunc: this.copyMostUsedFunc
          })
        }
      } else {
        // 4 大精简 Bento 分区（快捷工具 / 教学服务 / 信息化服务 / 图书与生活）
        ForEach(LINK, (item: LinkSet, index: number) => {
          ListItem() {
            GridComponent({
              gridData: item,
              gridIndex: index,
              pageInfo: this.pageInfo,
              copyMostUsedFunc: this.copyMostUsedFunc
            })
          }
        }, (item: LinkSet, index: number) => `section_${index}_${JSON.stringify(item.title)}`)
      }
    }
    .edgeEffect(EdgeEffect.Spring)
    .scrollBar(BarState.Off)
    .onScrollIndex((start: number) => {
      if (this.searchText.trim() === '') {
        this.currentListIndex = start;
      }
    })
    .width('100%')
    .height('100%')
    .margin({ top: 8 })
    .padding({ left: '12vp', right: '12vp' })
    .contentEndOffset(118)
    .clip(false) // 不裁剪越界内容，使上滑时列表穿到标题栏下方
    .cachedCount(3, true) // 缓存移出屏幕的列表项，穿透到标题栏下方时不消失
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  /** 设置页半模态：系统日历日程同步中心 */
  @Builder
  calendarSyncSheet() {
    Column({ space: 14 }) {
      Row() {
        Column({ space: 2 }) {
          Text('系统日历同步')
            .fontSize(19)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.normal_text'))
          Text('将课表与考试写入鸿蒙系统日历，支持自定义提前提醒')
            .fontSize(12)
            .fontColor($r('app.color.transparent_text'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          Image($r('app.media.close'))
            .width(18)
            .height(18)
            .draggable(false)
        }
        .width(34)
        .height(34)
        .onClick(() => {
          this.showCalendarSheet = false;
        })
      }
      .width('100%')

      Column() {
        Row({ space: 12 }) {
          Image($r('app.media.calendar_badge_clock_class'))
            .width(22)
            .height(22)
          Column({ space: 2 }) {
            Text('同步本学期上课日程')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.normal_text'))
            Text('选择提前提醒时间，写入默认学期所有课程')
              .fontSize(11.5)
              .fontColor($r('app.color.transparent_text'))
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Image($r('app.media.right_arrow'))
            .width(12)
            .height(12)
            .opacity(0.6)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 })
        .onClick(() => {
          this.showCalendarSheet = false;
          if (WriteCalendar.askForCalendar(2)) {
            WriteCalendar.setClassCalendar();
          }
        })

        Divider().color($r('app.color.grid_border')).margin({ left: 16, right: 16 })

        Row({ space: 12 }) {
          Image($r('app.media.calendar_badge_clock_exam'))
            .width(22)
            .height(22)
          Column({ space: 2 }) {
            Text('同步期末考试日程')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.normal_text'))
            Text('为全部待考科目自动创建考前提醒日程')
              .fontSize(11.5)
              .fontColor($r('app.color.transparent_text'))
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Image($r('app.media.right_arrow'))
            .width(12)
            .height(12)
            .opacity(0.6)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 })
        .onClick(() => {
          this.showCalendarSheet = false;
          if (WriteCalendar.askForCalendar(3)) {
            WriteCalendar.setExamCalendar();
          }
        })

        Divider().color($r('app.color.grid_border')).margin({ left: 16, right: 16 })

        Row({ space: 12 }) {
          Image($r('app.media.bell_slash'))
            .width(22)
            .height(22)
          Column({ space: 2 }) {
            Text('清除全部提醒日程')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.red'))
            Text('仅清理济事通创建的日历账户，不影响个人日程')
              .fontSize(11.5)
              .fontColor($r('app.color.transparent_text'))
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 })
        .onClick(() => {
          this.showCalendarSheet = false;
          if (WriteCalendar.askForCalendar(1)) {
            WriteCalendar.deleteCalendar();
          }
        })
      }
      .width('100%')
      .borderRadius(20)
      .backgroundColor($r('app.color.grid_background'))
      .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 16, bottom: 28 })
  }

  /** 设置页半模态：本地数据 ZIP 备份与恢复 */
  @Builder
  dataBackupSheet() {
    Column({ space: 14 }) {
      Row() {
        Column({ space: 2 }) {
          Text('数据备份与恢复')
            .fontSize(19)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.normal_text'))
          Text('将课表、考试、待办及附图打包为 ZIP，支持换机一键恢复')
            .fontSize(12)
            .fontColor($r('app.color.transparent_text'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          Image($r('app.media.close'))
            .width(18)
            .height(18)
            .draggable(false)
        }
        .width(34)
        .height(34)
        .onClick(() => {
          this.showBackupSheet = false;
        })
      }
      .width('100%')

      Column({ space: 10 }) {
        Button(this.backupBusy ? '正在处理中...' : '导出本地数据备份（ZIP）')
          .width('100%')
          .height(46)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .backgroundColor(BackgroundImage.switchColor)
          .borderRadius(16)
          .enabled(!this.backupBusy)
          .onClick(() => {
            this.exportLocalBackup();
          })

        Button('从 ZIP 备份文件恢复数据')
          .width('100%')
          .height(46)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(BackgroundImage.accentColor)
          .backgroundColor(BackgroundImage.darkMode ? '#2460A5FA' : '#140B4EA2')
          .borderRadius(16)
          .enabled(!this.backupBusy)
          .onClick(() => {
            this.importLocalBackup();
          })

        Text('提示：恢复操作将使用备份包中的课表、考试与待办覆盖本地对应数据，不含账号密码（账号凭证请使用「华为云凭据同步」）。')
          .fontSize(11.5)
          .lineHeight(17)
          .fontColor($r('app.color.transparent_text'))
          .padding({ left: 4, right: 4, top: 2 })
      }
      .width('100%')
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.grid_background'))
      .border({ width: BackgroundImage.cardBorderWidth, color: BackgroundImage.cardBorderColor })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 16, bottom: 28 })
  }

  /** 设置页内联 1 键深浅外观切换条 */
  @Builder
  quickAppearancePill(label: string, icon: Resource, mode: number) {
    Row({ space: 5 }) {
      Image(icon)
        .width(15)
        .height(15)
        .fillColor(BackgroundImage.colorMode === mode ? Color.White : BackgroundImage.accentColor)
        .draggable(false)
      Text(label)
        .fontSize(13)
        .fontWeight(BackgroundImage.colorMode === mode ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(BackgroundImage.colorMode === mode ? Color.White : $r('app.color.normal_text'))
        .maxLines(1)
    }
    .layoutWeight(1)
    .height(36)
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .borderRadius(14)
    .backgroundColor(BackgroundImage.colorMode === mode ? BackgroundImage.switchColor : Color.Transparent)
    .onClick(() => this.applyQuickColorMode(mode))
  }

  /**
   * 页面: 设置（现代分组卡片 + 清晰个人资料头 + 一键深浅切换 + 52vp 舒适行高）
   */
  @State avatar: ResourceStr | undefined = undefined;
  @Builder pageSettings() {
    List({ space: 14 }) {
      // 1. 账号与云同步（同济统一认证 + 华为云同步 + Canvas 签到账号）
      ListItemGroup() {
        ListItem() {
          Row({ space: 12 }) {
            Image(this.avatar)
              .width(58)
              .height(58)
              .borderRadius(29)
              .border({
                width: 1.5,
                color: BackgroundImage.darkMode ? '#4060A5FA' : '#260B4EA2'
              })
              .autoResize(true)
              .onClick(() => BackgroundImage.pickAvatar().then(() => {
                this.avatar = BackgroundImage.avatar;
              }))

            Column({ space: 4 }) {
              Text(this.nickname || this.stuID || '同济同学')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.normal_text'))
                .wordBreak(WordBreak.BREAK_ALL)
                .width('100%')

              Text(this.stuID !== '' ? `同济学号 ${this.stuID}` : '未绑定同济统一认证账号')
                .fontSize(12.5)
                .fontColor($r('app.color.transparent_text'))
                .width('100%')
            }
            .layoutWeight(1)

            Text('编辑账号')
              .fontSize(12.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(BackgroundImage.accentColor)
              .padding({ left: 12, right: 12, top: 7, bottom: 7 })
              .borderRadius(16)
              .backgroundColor(BackgroundImage.darkMode ? '#2460A5FA' : '#120B4EA2')
              .onClick(() => this.dialogController.open())
          }
          .width('100%')
          .padding({ left: 16, right: 14, top: 16, bottom: 16 })
        }

        ListItem() {
          this.settingCell(new ItemData(SettingId.HuaweiCloud, $r('app.string.huawei_account_cloud'), $r('app.media.cloud_sync')))
        }
        .height('52vp')
        .stateStyles({
          normal: { .backgroundColor(Color.Transparent) },
          clicked: { .backgroundColor($r('app.color.press_background')) }
        })
        .onClick(() => this.settingAction(SettingId.HuaweiCloud))

        ListItem() {
          this.settingCell(new ItemData(SettingId.CanvasAccounts, $r('app.string.canvas_accounts_setting'), $r('app.media.tj_canvas_sign')))
        }
        .height('52vp')
        .stateStyles({
          normal: { .backgroundColor(Color.Transparent) },
          clicked: { .backgroundColor($r('app.color.press_background')) }
        })
        .onClick(() => this.settingAction(SettingId.CanvasAccounts))
      }
      .width('100%')
      .divider({
        strokeWidth: '0.6vp',
        color: $r('app.color.grid_border'),
        startMargin: '50vp',
        endMargin: '16vp'
      })
      .backgroundColor(BackgroundImage.cardBgColor)
      .border({
        width: BackgroundImage.cardBorderWidth,
        color: BackgroundImage.cardBorderColor
      })
      .borderRadius(22)
      .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)
      .clip(true)

      // 2. 分组设置卡片（首组内置「一键深浅外观切换」分段条）
      ForEach(SettingsData.getSettingListData(), (item: ItemData[], groupIdx: number) => {
        ListItem() {
          Column({ space: 6 }) {
            if (this.settingsGroupTitle(groupIdx) !== '') {
              Text(this.settingsGroupTitle(groupIdx))
                .fontSize(12.5)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.transparent_text'))
                .padding({ left: 10 })
                .width('100%')
            }

            Column() {
              if (groupIdx === 0) {
                Column() {
                  Row({ space: 4 }) {
                    this.quickAppearancePill('浅色', $r('app.media.brightness'), ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT)
                    this.quickAppearancePill('深色', $r('app.media.moon'), ConfigurationConstant.ColorMode.COLOR_MODE_DARK)
                    this.quickAppearancePill('跟随系统', $r('app.media.follow_system'), ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET)
                  }
                  .width('100%')
                  .padding(4)
                  .borderRadius(16)
                  .backgroundColor(BackgroundImage.subtleBgColor)
                }
                .width('100%')
                .padding({ left: 12, right: 12, top: 12, bottom: 10 })

                Divider()
                  .color($r('app.color.grid_border'))
                  .margin({ left: 16, right: 16 })
              }

              ForEach(item, (cell: ItemData, cellIdx: number) => {
                if (cellIdx > 0) {
                  Divider()
                    .color($r('app.color.grid_border'))
                    .margin({ left: 50, right: 16 })
                }
                Row() {
                  this.settingCell(cell)
                }
                .height('52vp')
                .width('100%')
                .stateStyles({
                  normal: { .backgroundColor(Color.Transparent) },
                  clicked: { .backgroundColor(cell.others === undefined ? $r('app.color.press_background') : Color.Transparent) }
                })
                .onClick(() => this.settingAction(cell.id))
              })
            }
            .width('100%')
            .backgroundColor(BackgroundImage.cardBgColor)
            .border({
              width: BackgroundImage.cardBorderWidth,
              color: BackgroundImage.cardBorderColor
            })
            .borderRadius(22)
            .shadow(BackgroundImage.darkMode ? undefined : ShadowStyle.OUTER_DEFAULT_XS)
            .clip(true)
          }
          .width('100%')
        }
      })
    }
    .height('100%')
    .width('100%')
    .padding({ left: 12, right: 12 })
    .margin({ top: 6 })
    .scrollBar(BarState.Off)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .contentEndOffset(118)
    .clip(false) // 不裁剪越界内容，使上滑时列表穿到标题栏下方
    .cachedCount(3, true) // 缓存移出屏幕的列表项，穿透到标题栏下方时不消失
    .bindSheet($$this.showCalendarSheet, this.calendarSyncSheet(), {
      detents: [SheetSize.FIT_CONTENT, SheetSize.MEDIUM],
      preferType: SheetType.CENTER,
      backgroundColor: Color.Transparent,
      blurStyle: BlurStyle.Regular,
      showClose: false,
      enableFloatingDragBar: true,
      mode: SheetMode.OVERLAY
    })
  }

  settingAction(cellID: number) {
    switch (cellID) {
      case SettingId.ShowCheckIn:
      case SettingId.ShowRecentCourse:
      case SettingId.ShowExamDetail:
      case SettingId.WebAutoDarkMode:
      case SettingId.WebBackPress:
      case SettingId.ShowTodo:
      case SettingId.ShowCanvasSignIn:
      case SettingId.ShowSecondClass:
        break;

      case SettingId.ThemeSetting:
        pushIndexPage(this.pageInfo, 'ThemeSetting', [this.windowRect.width, this.windowRect.height]);
        break;

      case SettingId.HuaweiCloud:
        pushIndexPage(this.pageInfo, 'HuaweiAccount');
        break;

      case SettingId.CanvasAccounts:
        pushIndexPage(this.pageInfo, 'CanvasSignIn');
        break;

      case SettingId.HomeCards:
        this.showHomeSettings = true;
        break;

      case SettingId.CalendarSync:
        this.showCalendarSheet = true;
        break;

      case SettingId.DataBackup:
        this.showBackupSheet = true;
        break;

      case SettingId.AutoSync:
        pushIndexPage(this.pageInfo, 'SyncSettings');
        break;

      case SettingId.AddDesktopForm:
        pushIndexPage(this.pageInfo, 'AddCard');
        break;

      case SettingId.ClearCalendar:
        if (WriteCalendar.askForCalendar(1)) {
          WriteCalendar.deleteCalendar();
        }
        break;

      case SettingId.AddClassNotification:
        if (WriteCalendar.askForCalendar(2)) {
          WriteCalendar.setClassCalendar();
        }
        break;

      case SettingId.AddExamNotification:
        if (WriteCalendar.askForCalendar(3)) {
          WriteCalendar.setExamCalendar();
        }
        break;

      case SettingId.StorageStat:
        pushIndexPage(this.pageInfo, 'CleanStorage');
        break;

      case SettingId.Help:
        pushIndexPage(this.pageInfo, 'Help');
        break;

      case SettingId.About:
        pushIndexPage(this.pageInfo, 'About');
        break;

      default:
        this.showMessage($r('app.string.under_construction'));
        break;
    }
  }

  /**
   * Tabs 主控程序
   */
  // defPlaceholder = new ComponentContent(this.getUIContext(), wrapBuilder(SplitPlaceholder));
  pageInfo: NavPathStack = new NavPathStack();
  // 分栏模式偏好（自适应/强制单栏），.mode()绑定此值才能保持自适应；
  // isSplit存onNavigationModeChange回报的实际模式，供Webview等页面判断
  @StorageLink('adaptSplit') adaptSplit: NavigationMode = NavigationMode.Auto;
  @StorageLink('isSplit') isSplit: NavigationMode = NavigationMode.Auto;

  build() {
    Stack() {
      // 鸿蒙原生沉浸光感与星光微粒底层（延伸至状态栏顶部且位于主内容卡片之后，无缝衔接状态栏、不遮挡卡片）
      ImmersiveAtmosphere({
        level: BackgroundImage.immersionLevel,
        particleEnabled: BackgroundImage.particleEnabled,
        isDark: BackgroundImage.darkMode,
        previewMode: false,
        hasWallpaper: false
      })
      .bindSheet($$this.showBackupSheet, this.dataBackupSheet(), {
        detents: [SheetSize.FIT_CONTENT, SheetSize.MEDIUM],
        preferType: SheetType.CENTER,
        backgroundColor: Color.Transparent,
        blurStyle: BlurStyle.Regular,
        showClose: false,
        enableFloatingDragBar: true,
        mode: SheetMode.OVERLAY
      })

      HdsNavigation(this.pageInfo) {
        HdsTabs({ controller: this.tabsController }) {
          /**
           * Tab: 首页
           */
          TabContent() {
            this.pageStart()
          }
          .padding({ left: 7, right: 7 })
          .backgroundColor(Color.Transparent)
          .tabBar(this.tabBuilder($r('app.string.page_start'), 0, $r('app.media.tab0_selected'), $r('app.media.tab0_unselected')))
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
          .clip(false) // 放行列表越界绘制，使其能穿到外层标题栏下方

          /**
           * Tab: 功能
           */
          TabContent() {
            this.pageFunction()
          }
          .padding({ left: 7, right: 7 })
          .backgroundColor(Color.Transparent)
          .tabBar(this.tabBuilder($r('app.string.page_function'), 1, $r('app.media.tab1_selected'), $r('app.media.tab1_unselected')))
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
          .clip(false) // 放行列表越界绘制，使其能穿到外层标题栏下方

          /**
           * Tab: 设置
           */
          TabContent() {
            this.pageSettings()
          }
          .padding({ left: 7, right: 7 })
          .backgroundColor(Color.Transparent)
          .tabBar(this.tabBuilder($r('app.string.page_settings'), 2, $r('app.media.tab2_selected'),
            $r('app.media.tab2_unselected')))
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
          .clip(false) // 放行列表越界绘制，使其能穿到外层标题栏下方

        }
        .vertical(false)
        .barPosition(BarPosition.End)
        // 关闭左右滑动切页与切页动画：标题栏高度随 Tab 变化（功能页多出 bottomBuilder），
        // 滑动过程中两页会一起被挤压，改为点按瞬间切换
        // .scrollable(false)
        .animationDuration(0)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .clip(false) // 放行各页的越界绘制，使其能穿到外层标题栏下方
        .onAnimationStart((_index: number, targetIndex: number) => {
          if (this.currentIndex !== targetIndex) {
            this.currentIndex = targetIndex;
            if (targetIndex !== 1) this.exitFunctionSearch();
          }
        })
        .onChange((index: number) => { // 左右滑动时，这个要等到动画播放完毕，有延迟
          if (this.currentIndex !== index) {
            this.currentIndex = index;
            if (index !== 1) this.exitFunctionSearch();
          }
        })
        .barOverlap(true)
        .barFloatingStyle({
          barBottomMargin: 18,
          systemMaterialEffect: {
            materialType: BackgroundImage.getHdsMaterialType(),
            materialLevel: BackgroundImage.getHdsMaterialLevel()
          }
        })
      }
      .enableDragBar(true)
      .navBarWidth('360vp')
      .navBarWidthRange({ minWidth: '336vp', maxWidth: '50%' })
      .hideBackButton(true)
      .hideToolBar(true)
      .titleMode(HdsNavigationTitleMode.MINI)
      .titleBar({
        enableComponentSafeArea: true,
        content: {
          title: { mainTitle: this.tabTitle() },
          menu: this.currentIndex === 0 ? {
            value: [
              {
                content: {
                  icon: $r('app.media.bell'),
                  action: (): void => this.openNotifications()
                },
                badge: {
                  count: this.notificationCount
                }
              },
              {
                content: {
                  icon: $r('app.media.setting'),
                  action: (): void => {
                    this.showHomeSettings = true;
                  }
                }
              }
            ]
          } : (this.currentIndex === 1 ? {
            value: [{
              content: {
                icon: this.functionSearchMode ? $r('sys.symbol.xmark') : $r('sys.symbol.magnifyingglass'),
                action: (): void => this.toggleFunctionSearch()
              }
            }]
          } : {
            value: [{
              content: {
                icon: $r('app.media.person'),
                action: (): void => pushNewUrl($r('app.string.GeRenZhongXin'), 'https://all.tongji.edu.cn', this.pageInfo)
              }
            }]
          }),
          bottomBuilder: this.currentIndex === 1 ? {
            builder: (): void => this.functionTitleArea(),
            height: '59vp'
          } : undefined
        },
        style: {
          scrollEffectOpts: {
            enableScrollEffect: false,
            scrollEffectType: ScrollEffectType.GRADIENT_BLUR
          },
          systemMaterialEffect: {
            materialType: BackgroundImage.getHdsMaterialType(),
            materialLevel: BackgroundImage.getHdsMaterialLevel()
          }
        }
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP])
      .backgroundColor(Color.Transparent)
      .mode(NavigationMode.Auto)
      .onNavigationModeChange((mode: NavigationMode) => {
        this.isSplit = mode;
      })
      .bindSheet($$this.showHomeSettings, this.homeSettingsSheet(), {
        detents: [SheetSize.FIT_CONTENT, SheetSize.MEDIUM],
        preferType: SheetType.CENTER,
        backgroundColor: Color.Transparent,
        blurStyle: BlurStyle.Regular,
        showClose: false,
        enableFloatingDragBar: true,
        mode: SheetMode.OVERLAY
      })
    }
    .height('100%')
    .width('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .backgroundColor($r('app.color.normal_background'))
    .bindSheet($$this.showNotifications, this.notificationSheet(), {
      detents: [SheetSize.MEDIUM, SheetSize.LARGE],
      preferType: SheetType.CENTER,
      backgroundColor: Color.Transparent,
      blurStyle: BlurStyle.Regular,
      showClose: false,
      enableFloatingDragBar: true,
      mode: SheetMode.OVERLAY
    })
  }
}
