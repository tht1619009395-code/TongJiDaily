/**
 * 同济绳网（TJ Inter-Knot）V2.0.0 统一领域数据模型（100% 自研）
 */

export const APP_BUNDLE_NAME: string = 'com.tongji.daily';
export const APP_VERSION_NAME: string = '2.0.0';
export const APP_VERSION_TAG: string = 'V2.0.0';
export const APP_VERSION_CODE: number = 2000000;
export const AUTHOR_GITHUB_USER: string = 'tht1619009395-code';
export const AUTHOR_GITHUB_URL: string = 'https://github.com/tht1619009395-code';
export const PROJECT_REPO_URL: string = 'https://github.com/tht1619009395-code/TongJiDaily';
export const CONTACT_QQ: string = '1619009395';

export const COURSE_COLOR_PALETTE: string[] = [
  '#93C5FD', '#86EFAC', '#FDE68A', '#F9A8D4', '#C4B5FD',
  '#67E8F9', '#FDBA74', '#FCA5A5', '#A5B4FC', '#5EEAD4'
];

export interface CourseRecord {
  id: string;
  name: string;
  teacher: string;
  location: string;
  /** 0=周日, 1=周一 .. 6=周六 */
  dayOfWeek: number;
  /** 1..11 节次数组 */
  periods: number[];
  /** 1..20 教学周次数组 */
  weeks: number[];
  colorHex: string;
  credits: string;
}

export interface SemesterConfig {
  name: string;
  /** 第 1 周前一天（周日 00:00）时间戳 */
  sundayBeginMs: number;
  totalWeeks: number;
}

export interface ExamRecord {
  id: string;
  subject: string;
  location: string;
  /** YYYY-MM-DD HH:mm~HH:mm */
  timeText: string;
  examType: string;
  startStampMs: number;
  endStampMs: number;
}

export interface TodoRecord {
  id: string;
  title: string;
  courseName: string;
  dueText: string;
  dueStampMs: number;
  channel: string;
  priority: number;
  completed: boolean;
}

export interface GpaRecord {
  id: string;
  name: string;
  credits: number;
  /** 优(5.0) / 良(4.0) / 中(3.0) / 及格(2.0) / 不及格(0.0) */
  gradeCode: string;
}

export interface CanvasAccountMeta {
  id: string;
  displayName: string;
  groupName: string;
  selected: boolean;
  pinned: boolean;
  tokenPreview: string;
}

export interface CanvasAccountFull extends CanvasAccountMeta {
  accessToken: string;
}

export interface CanvasSignItemResult {
  accountId: string;
  displayName: string;
  status: string;
  label: string;
  positive: boolean;
  detail: string;
  httpCode: number;
}

export interface CanvasHistoryRecord {
  id: string;
  timestampMs: number;
  qrUrl: string;
  successCount: number;
  totalCount: number;
  summary: string;
}

/** 0=跟随系统, 1=浅色, 2=深色 */
export type ThemeModeValue = 0 | 1 | 2;
/** 0=弱, 1=均衡, 2=强 */
export type ImmersionLevelValue = 0 | 1 | 2;

export interface AppSettings {
  nickname: string;
  themeMode: ThemeModeValue;
  immersionLevel: ImmersionLevelValue;
  particlesEnabled: boolean;
  showCanvasCard: boolean;
  showScheduleCard: boolean;
  showExamCard: boolean;
  showTodoCard: boolean;
  webBackPressHome: boolean;
}

export interface FormRegistryItem {
  formId: string;
  formName: string;
  dimension: number;
  location: number;
  activeTab: number;
}

export interface WebPageParam {
  title: string;
  url: string;
  rawfile?: string;
  extractMode?: 'none' | 'schedule' | 'exam';
}

export interface CanvasSignNavParam {
  qrUrl?: string;
}

export function createDefaultSettings(): AppSettings {
  return {
    nickname: '同济人',
    themeMode: 0,
    immersionLevel: 1,
    particlesEnabled: true,
    showCanvasCard: true,
    showScheduleCard: true,
    showExamCard: true,
    showTodoCard: true,
    webBackPressHome: true
  };
}

export function generateId(prefix: string): string {
  const rand = Math.floor(Math.random() * 1000000).toString(36);
  return `${prefix}_${Date.now().toString(36)}_${rand}`;
}
