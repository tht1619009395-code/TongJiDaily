import { webview } from '@kit.ArkWeb';
import { ExceptionPrompt, MarginType } from '@kit.ArkUI';
import ScheduleManager from '../utils/Classes/ScheduleManager';
import PasswordDialog from '../view/PasswordDialog';
import accountInfoProvider from '../utils/Encryption';
import BackgroundImage, { presetColor } from '../utils/BgImageManager';
import { NavWallpaperBackdrop } from '../view/NavWallpaperBackdrop';
import { fillInformationJS, truncateString } from '../utils/tools';
import UnifiedPreferences, { PASSWORD_KEY, REMIND_KEY, UID_KEY } from '../utils/UnifyPreference';
import { classAttribute, COVER_MODE, semesterAttribute } from '../constants/ScheduleSources';
import {
  parseTongjiExamItems,
  parseTongjiTimetableItems,
  TongjiRawCourseItem,
  TongjiRawExamItem,
  toSundayWeekStart
} from '../utils/tongji/TongjiScheduleParser';

interface TongjiScheduleExtractPayload {
  semesterName?: string;
  startTimeMs?: number;
  courses?: TongjiRawCourseItem[];
}

/**
 * 在同济 1 系统（1.tongji.edu.cn）已登录页面中提取课表数据：
 * 优先解析页面渲染的课表网格（兼容 ElementUI/AntD 课表视图），同时尝试调用同源课表接口。
 */
const TONGJI_SCHEDULE_EXTRACT_JS: string = `
(async () => {
  const out = { semesterName: '', startTimeMs: 0, courses: [] };
  try {
    const titleEl = document.querySelector('.el-select input, .term-name, [class*="term"] input, [class*="semester"]');
    if (titleEl) {
      out.semesterName = (titleEl.value || titleEl.textContent || '').trim();
    }
  } catch (e) {}

  // 路径 1：尝试同济 1 系统同源课表接口
  const endpoints = [
    '/api/arrangementservice/manualArrange/findStudentTimetable',
    '/api/electionservice/student/findStudentTimetable',
    '/api/arrangementservice/student/findStudentTimetable'
  ];
  for (let i = 0; i < endpoints.length; i++) {
    try {
      const resp = await fetch(endpoints[i], { credentials: 'include' });
      if (!resp.ok) continue;
      const json = await resp.json();
      const list = Array.isArray(json?.data) ? json.data : (Array.isArray(json?.data?.list) ? json.data.list : []);
      if (list.length > 0) {
        for (let j = 0; j < list.length; j++) {
          const item = list[j] || {};
          const times = Array.isArray(item.timeTableList) && item.timeTableList.length > 0 ? item.timeTableList : [item];
          for (let k = 0; k < times.length; k++) {
            const t = times[k] || {};
            out.courses.push({
              courseName: item.courseName || t.courseName || '',
              courseCode: item.courseCode || item.classCode || t.courseCode || '',
              teacherName: item.teacherName || t.teacherName || '',
              roomName: t.roomIdI18n || t.roomName || item.roomName || '',
              campusName: t.campusI18n || item.campusI18n || '',
              dayOfWeek: Number(t.dayOfWeek || item.dayOfWeek || 1),
              timeStart: Number(t.timeStart || t.startTime || item.timeStart || 1),
              timeEnd: Number(t.timeEnd || t.endTime || item.timeEnd || t.timeStart || 1),
              weeks: Array.isArray(t.weeks) ? t.weeks : (Array.isArray(item.weeks) ? item.weeks : []),
              weeksText: t.weeksStr || item.weeksStr || t.weekStr || '',
              credits: item.credits !== undefined ? String(item.credits) : '0'
            });
          }
        }
        if (out.courses.length > 0) {
          return JSON.stringify(out);
        }
      }
    } catch (e) {}
  }

  // 路径 2：DOM 表格兜底提取（适用于页面已渲染出周课表表格时）
  try {
    const tables = document.querySelectorAll('table');
    for (let t = 0; t < tables.length; t++) {
      const rows = tables[t].querySelectorAll('tbody tr');
      if (rows.length < 4) continue;
      for (let r = 0; r < rows.length; r++) {
        const cells = rows[r].querySelectorAll('td');
        if (cells.length < 7) continue;
        for (let c = 1; c < cells.length && c <= 7; c++) {
          const text = (cells[c].innerText || '').trim();
          if (text.length < 2) continue;
          const lines = text.split(/\\n+/).map(s => s.trim()).filter(Boolean);
          if (lines.length === 0) continue;
          const weekMatch = text.match(/[0-9,~\\-]+[单双]?周/);
          out.courses.push({
            courseName: lines[0],
            courseCode: 'DOM_' + r + '_' + c,
            teacherName: lines.length > 1 ? lines[1] : '',
            roomName: lines.length > 2 ? lines[2] : '',
            dayOfWeek: c,
            timeStart: r + 1,
            timeEnd: Math.min(12, r + 2),
            weeksText: weekMatch ? weekMatch[0] : '1-16周',
            credits: '0'
          });
        }
      }
      if (out.courses.length > 0) break;
    }
  } catch (e) {}

  return JSON.stringify(out);
})()
`;

const TONGJI_EXAM_EXTRACT_JS: string = `
(async () => {
  const exams = [];
  const endpoints = [
    '/api/arrangementservice/examArrange/studentExamQuery',
    '/api/arrangementservice/student/findStudentExams'
  ];
  for (let i = 0; i < endpoints.length; i++) {
    try {
      const resp = await fetch(endpoints[i], { credentials: 'include' });
      if (!resp.ok) continue;
      const json = await resp.json();
      const list = Array.isArray(json?.data) ? json.data : (Array.isArray(json?.data?.list) ? json.data.list : []);
      if (list.length > 0) {
        for (let j = 0; j < list.length; j++) {
          const it = list[j] || {};
          exams.push({
            courseCode: it.courseCode || it.classCode || ('TJ_EXAM_' + (j + 1)),
            courseName: it.courseName || '',
            examType: it.examTypeName || it.examType || '期末考试',
            examDate: it.examDate || it.date || '',
            startTime: it.startTime || it.beginTime || '',
            endTime: it.endTime || '',
            roomName: it.roomName || it.classroom || '',
            buildingName: it.buildingName || '',
            campusName: it.campusName || it.campusI18n || '',
            seatNo: it.seatNo ? String(it.seatNo) : '',
            remark: it.remark || ''
          });
        }
        if (exams.length > 0) return JSON.stringify(exams);
      }
    } catch (e) {}
  }

  // DOM 表格兜底提取考试安排
  try {
    const rows = document.querySelectorAll('table tbody tr');
    for (let r = 0; r < rows.length; r++) {
      const tds = Array.from(rows[r].querySelectorAll('td')).map(td => (td.innerText || '').trim());
      if (tds.length < 4) continue;
      const rowText = tds.join(' ');
      const dm = rowText.match(/(\\d{4}[\\-\\/.]\\d{1,2}[\\-\\/.]\\d{1,2})/);
      const tm = rowText.match(/(\\d{1,2}:\\d{2})\\s*[~\\-–—至]\\s*(\\d{1,2}:\\d{2})/);
      if (!dm) continue;
      exams.push({
        courseCode: tds[0] || ('TJ_EXAM_' + (r + 1)),
        courseName: tds[1] || tds[0] || '未知课程',
        examType: '考试',
        examDate: dm[1],
        startTime: tm ? tm[1] : '08:00',
        endTime: tm ? tm[2] : '10:00',
        roomName: tds.length > 4 ? tds[4] : '',
        buildingName: '',
        campusName: tds.length > 5 ? tds[5] : '',
        seatNo: '',
        remark: ''
      });
    }
  } catch (e) {}

  return JSON.stringify(exams);
})()
`;

function unwrapJsJson(raw: string): string {
  const trimmed = raw.trim();
  if (trimmed.startsWith('"') && trimmed.endsWith('"')) {
    try {
      return String(JSON.parse(trimmed));
    } catch (_e) {
      return trimmed;
    }
  }
  return trimmed;
}

@Builder
export function GetBuilder(_name: string, param?: Object[]) {
  if (param && param.length >= 2) {
    TongjiGetSchedulePage({ title: param[0] as ResourceStr, url: param[1] as string });
  } else {
    TongjiGetSchedulePage();
  }
}

@Entry
@Component
struct TongjiGetSchedulePage {
  webviewController: webview.WebviewController = new webview.WebviewController();
  title: ResourceStr = '导入同济课表';
  url: string = 'https://1.tongji.edu.cn/myCourses';
  webBackPress: boolean = UnifiedPreferences.getBoolSync('webBackPress', true);
  webAutoDarkMode: boolean = UnifiedPreferences.getBoolSync('webAutoDarkMode', true);

  @State loadingProgress: number = 0;
  @State loadError: string = '';
  @State showGetHint: boolean = true;
  @State showSelectTerm: boolean = false;
  @State semesterName: string = '同济新学期';
  @State startTime: number = toSundayWeekStart(Date.now());
  @State selectIndex: number = ScheduleManager.displaySemester;
  @State semesters: semesterAttribute[] = ScheduleManager.semesters;

  private parsedCourses: classAttribute[] = [];
  private haveTriedLogin: boolean = false;
  pathStack: NavPathStack = new NavPathStack();

  dialogController: CustomDialogController = new CustomDialogController({
    builder: PasswordDialog({
      isFromSetting: false,
      onConfirm: () => {
        this.haveTriedLogin = true;
        this.webviewController.runJavaScript(fillInformationJS);
      }
    }),
    autoCancel: false
  });

  private isExamMode(): boolean {
    return this.url.includes('Exam') || this.url.includes('exam');
  }

  private toast(msg: ResourceStr): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2200 });
    } catch (_e) {
      // ignore
    }
  }

  private handleExtractClick(): void {
    const currentUrl = this.webviewController.getUrl();
    if (!currentUrl.includes('1.tongji.edu.cn')) {
      this.toast('请先完成同济统一身份认证登录，进入 1.tongji.edu.cn 页面后再点击获取');
      return;
    }

    if (this.isExamMode()) {
      this.webviewController.runJavaScript(TONGJI_EXAM_EXTRACT_JS, (error, result) => {
        if (error || !result) {
          this.toast($r('app.string.get_exam_info_err_msg'));
          return;
        }
        try {
          const rawArr = JSON.parse(unwrapJsJson(result)) as TongjiRawExamItem[];
          const exams = parseTongjiExamItems(rawArr);
          if (exams.length === 0) {
            this.toast('未在当前页面检测到考试安排，请先打开「我的考试」页面后重试');
            return;
          }
          this.toast(`成功提取 ${exams.length} 场考试`);
          this.pathStack.pop(JSON.stringify(exams));
        } catch (_e) {
          this.toast($r('app.string.auto_get_exam_info_fail_msg'));
        }
      });
      return;
    }

    this.webviewController.runJavaScript(TONGJI_SCHEDULE_EXTRACT_JS, (error, result) => {
      if (error || !result) {
        this.toast('提取课表失败，请确认已在 1.tongji.edu.cn 打开「我的课表」页面');
        return;
      }
      try {
        const payload = JSON.parse(unwrapJsJson(result)) as TongjiScheduleExtractPayload;
        const courses = parseTongjiTimetableItems(payload.courses ?? []);
        if (courses.length === 0) {
          this.toast('当前页面尚未加载出课程表，请切换到「我的课表」视图后再点右上角获取');
          return;
        }
        this.parsedCourses = courses;
        this.semesterName = (payload.semesterName && payload.semesterName !== '')
          ? payload.semesterName
          : `同济学期(${new Date().getFullYear()})`;
        this.startTime = payload.startTimeMs && payload.startTimeMs > 0
          ? toSundayWeekStart(payload.startTimeMs)
          : toSundayWeekStart(Date.now());
        this.semesters = ScheduleManager.semesters;
        this.showSelectTerm = true;
      } catch (_e) {
        this.toast('解析同济课表数据失败，请刷新页面后重试');
      }
    });
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Web({ src: this.url, controller: this.webviewController })
          .javaScriptProxy({
            object: accountInfoProvider,
            name: 'infoProvider',
            methodList: ['getUID', 'getPassword'],
            controller: this.webviewController,
            asyncMethodList: []
          })
          .domStorageAccess(true)
          .javaScriptAccess(true)
          .width('100%')
          .height('100%')
          .darkMode(this.webAutoDarkMode ? WebDarkMode.Auto : WebDarkMode.Off)
          .forceDarkAccess(this.webAutoDarkMode)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
          .backgroundColor(BackgroundImage.blurLevel === undefined ? undefined : Color.Transparent)
          .onErrorReceive((event) => {
            if (event && event.request.isMainFrame()) {
              this.loadError = event.error.getErrorInfo();
            }
          })
          .onProgressChange((event) => {
            if (event) {
              this.loadingProgress = event.newProgress;
            }
          })
          .onPageBegin(() => {
            this.loadError = '';
          })
          .onPageEnd(() => {
            const currentUrl = this.webviewController.getUrl();
            if (!this.haveTriedLogin && (currentUrl.includes('iam.tongji.edu.cn') || currentUrl.includes('ids.tongji.edu.cn'))) {
              if (!(UnifiedPreferences.hasSync(UID_KEY) && UnifiedPreferences.hasSync(PASSWORD_KEY))) {
                if (UnifiedPreferences.getBoolSync(REMIND_KEY, true)) {
                  this.dialogController.open();
                }
              } else {
                this.haveTriedLogin = true;
                this.webviewController.runJavaScript(fillInformationJS, () => {});
              }
            }
          })

        if (this.loadError !== '') {
          Column() {
            Column() {
              Image($r('app.media.thinking'))
                .layoutWeight(1)
                .objectFit(ImageFit.Contain)
                .constraintSize({ maxWidth: '60%', maxHeight: 300 })
              Text($r('app.string.network_error'))
                .fontWeight(FontWeight.Bold)
                .fontSize(26)
                .fontColor($r('app.color.red'))
              Text($r('app.string.network_error_explain', this.loadError))
                .textAlign(TextAlign.Center)
                .margin({ top: 6, bottom: 10 })
              Row({ space: 6 }) {
                Button($r('app.string.refresh'))
                  .onClick(() => this.webviewController.refresh())
                Button($r('app.string.close_this_hint'))
                  .onClick(() => {
                    this.loadError = '';
                  })
              }
            }
            .padding({ left: 12, right: 12 })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        }

        ExceptionPrompt({
          options: {
            tip: this.isExamMode()
              ? '登录同济 1 系统进入「我的考试」后，点右上角按钮提取考试信息'
              : '登录同济 1 系统进入「我的课表」后，点右上角按钮导入 12 节次课表',
            marginType: MarginType.DEFAULT_MARGIN,
            marginTop: 7,
            isShown: this.showGetHint,
            icon: $r('app.media.lightbulb')
          },
          onTipClick: () => {
            this.showGetHint = false;
          }
        })

        Line()
          .visibility(this.loadingProgress === 100 ? Visibility.None : Visibility.Visible)
          .width(`${this.loadingProgress}%`)
          .height(4)
          .startPoint([0, 0])
          .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor);
      }
      .height('100%')
      .width('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
    }
    .title(this.customTitle(), {
      backgroundBlurStyle: BackgroundImage.titleBarBlurStyle,
      backgroundColor: BackgroundImage.navTitleBgColor
    })
    .hideBackButton(true)
    .backgroundColor(BackgroundImage.pageBgColor)
    .background(NavWallpaperBackdrop())
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
    .onBackPressed(() => {
      this.webviewController.terminateRenderProcess();
      if (!this.isExamMode()) {
        this.pathStack.pop(this.selectIndex);
        return true;
      }
      return false;
    })
  }

  @Builder
  customTitle() {
    Row({ space: 6 }) {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.close'))
          .height(22)
          .draggable(false)
      }
      .height(40)
      .width(40)
      .onClick(() => {
        this.webviewController.terminateRenderProcess();
        this.pathStack.pop(this.isExamMode() ? '' : this.selectIndex);
      })

      Text(this.title)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.refresh'))
          .height(22)
          .draggable(false)
      }
      .height(40)
      .width(40)
      .onClick(() => this.webviewController.refresh())

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        Image($r('app.media.get'))
          .height(22)
          .draggable(false)
      }
      .height(40)
      .width(40)
      .onClick(() => this.handleExtractClick())
      .bindSheet($$this.showSelectTerm, this.selectTerm(), {
        detents: [SheetSize.LARGE],
        preferType: SheetType.CENTER,
        backgroundColor: Color.Transparent,
        blurStyle: BlurStyle.Regular,
        enableOutsideInteractive: false,
        enableFloatingDragBar: true,
        title: { title: `已提取 ${this.parsedCourses.length} 门课程`, subtitle: '新建或选择已有学期以保存课表' }
      })
    }
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center)
    .height(56)
    .width('100%')
  }

  @Builder
  selectTerm() {
    Column() {
      Row() {
        Text('名称')
          .margin({ left: 40 })
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
        Text('学期开始日期')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
      }
      .justifyContent(FlexAlign.SpaceBetween)
      .margin({ bottom: 6 })
      .width('100%')

      Scroll() {
        Column() {
          Row({ space: 5 }) {
            Image($r('app.media.add'))
              .width(25)
              .height(25)
            Text($r('app.string.new_semester', this.semesterName))
              .layoutWeight(1)
            Text(new Date(this.startTime).toLocaleString('zh-cn', { year: 'numeric', month: '2-digit', day: '2-digit' }))
          }
          .height(50)
          .width('100%')
          .onClick(() => {
            ScheduleManager.newSemester(
              this.semesterName,
              '从同济 1 系统导入',
              this.startTime,
              Date.now(),
              0,
              this.parsedCourses
            );
            this.semesters = ScheduleManager.semesters;
            this.selectIndex = this.semesters.length - 1;
            this.showSelectTerm = false;
            this.toast($r('app.string.have_saved', truncateString(this.semesterName, 10)));
          })

          ForEach(this.semesters, (singleTerm: semesterAttribute, index: number) => {
            Divider();
            Row({ space: 5 }) {
              Image($r('app.media.selected'))
                .width(25)
                .height(25)
                .visibility(index === this.selectIndex ? Visibility.Visible : Visibility.Hidden);
              Text(singleTerm.name)
                .layoutWeight(1)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(new Date(singleTerm.beginTime).toLocaleString('zh-cn', { year: 'numeric', month: '2-digit', day: '2-digit' }))
            }
            .alignItems(VerticalAlign.Center)
            .height(50)
            .width('100%')
            .onClick(() => {
              this.selectIndex = index;
            })
          })
        }
        .width('100%')
        .padding({ left: 10, right: 10 })
      }
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: false })
      .width('100%')
      .align(Alignment.Top)
      .layoutWeight(1)

      Text($r('app.string.retain_color_priority'))
        .margin({ top: 5, bottom: 5 })

      Row() {
        Button($r('app.string.append'))
          .buttonStyle(ButtonStyleMode.NORMAL)
          .fontColor(presetColor[BackgroundImage.themeColor].accentColor)
          .width('25%')
          .onClick(() => {
            ScheduleManager.coverExistSemester(this.selectIndex, this.parsedCourses, COVER_MODE.APPEND, true);
            this.showSelectTerm = false;
            this.toast($r('app.string.have_appended', truncateString(this.semesters[this.selectIndex].name, 10)));
          })

        Button($r('app.string.cover'))
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .fontColor(presetColor[BackgroundImage.themeColor].accentColor)
          .width('25%')
          .onClick(() => {
            ScheduleManager.coverExistSemester(this.selectIndex, this.parsedCourses, COVER_MODE.COVER, true);
            this.showSelectTerm = false;
            this.toast($r('app.string.have_covered', truncateString(this.semesters[this.selectIndex].name, 10)));
          })

        Button($r('app.string.cover_duplicate'))
          .buttonStyle(ButtonStyleMode.EMPHASIZED)
          .backgroundColor(presetColor[BackgroundImage.themeColor].accentColor)
          .width('50%')
          .onClick(() => {
            ScheduleManager.coverExistSemester(this.selectIndex, this.parsedCourses, COVER_MODE.COVER_DUPLICATE, true);
            this.showSelectTerm = false;
            this.toast($r('app.string.have_covered', truncateString(this.semesters[this.selectIndex].name, 10)));
          })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, bottom: 16 })
  }
}
