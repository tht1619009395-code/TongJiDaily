/**
 * 同济大学 Canvas 课堂批量签到数据模型（兼容 Android/iOS TongJi_Canvas）。
 */

export enum CanvasSignStatus {
  PENDING = 'PENDING',
  SIGNING = 'SIGNING',
  SUCCESS = 'SUCCESS',
  ALREADY_SIGNED = 'ALREADY_SIGNED',
  QR_EXPIRED = 'QR_EXPIRED',
  CREDENTIAL_EXPIRED = 'CREDENTIAL_EXPIRED',
  NOT_ENROLLED = 'NOT_ENROLLED',
  FAILED = 'FAILED',
  NETWORK_ERROR = 'NETWORK_ERROR'
}

export function isSignedCanvasStatus(status: CanvasSignStatus): boolean {
  return status === CanvasSignStatus.SUCCESS || status === CanvasSignStatus.ALREADY_SIGNED;
}

export function isRetryableCanvasStatus(status: CanvasSignStatus): boolean {
  return status === CanvasSignStatus.FAILED ||
    status === CanvasSignStatus.QR_EXPIRED ||
    status === CanvasSignStatus.NETWORK_ERROR ||
    status === CanvasSignStatus.PENDING;
}

export function statusLabelOf(status: CanvasSignStatus): string {
  switch (status) {
    case CanvasSignStatus.PENDING:
      return '等待中';
    case CanvasSignStatus.SIGNING:
      return '签到中';
    case CanvasSignStatus.SUCCESS:
      return '签到成功';
    case CanvasSignStatus.ALREADY_SIGNED:
      return '已签过';
    case CanvasSignStatus.QR_EXPIRED:
      return '二维码过期';
    case CanvasSignStatus.CREDENTIAL_EXPIRED:
      return '登录失效';
    case CanvasSignStatus.NOT_ENROLLED:
      return '未加入课程';
    case CanvasSignStatus.NETWORK_ERROR:
      return '网络异常';
    case CanvasSignStatus.FAILED:
    default:
      return '签到失败';
  }
}

export interface CanvasAccount {
  id: string;
  displayName: string;
  studentId: string;
  pinned: boolean;
  addedAt: number;
  lastVerifiedAt: number;
}

export interface CanvasCourseGroup {
  id: string;
  name: string;
  memberIds: string[];
  pinned: boolean;
}

export interface CanvasSignOutcome {
  accountId: string;
  displayName: string;
  status: CanvasSignStatus;
  message: string;
  courseName: string;
  httpStatus: number;
  elapsedMs: number;
  htmlBody: string;
}

export interface CanvasVerifyResult {
  valid: boolean;
  name: string;
  studentId: string;
  displayName: string;
  message: string;
  httpStatus: number;
}

export interface CanvasSignInParams {
  url: string;
  accountIds: string[];
}

export interface CanvasHistoryAccountItem {
  name: string;
  status: CanvasSignStatus;
  message: string;
  http: number;
  elapsed: number;
}

export interface CanvasHistoryRun {
  id: string;
  time: number;
  course: string;
  courseName: string;
  accounts: CanvasHistoryAccountItem[];
}

export interface BatchSignTarget {
  accountId: string;
  displayName: string;
  cookieValue: string;
}

export interface CanvasStoreSnapshot {
  accounts: CanvasAccount[];
  courses: CanvasCourseGroup[];
  selectedIds: string[];
}
