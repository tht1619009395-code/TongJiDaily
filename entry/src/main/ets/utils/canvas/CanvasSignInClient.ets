import { rcp } from '@kit.RemoteCommunicationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';
import {
  BatchSignTarget,
  CanvasSignOutcome,
  CanvasSignStatus,
  CanvasVerifyResult
} from './CanvasModels';
import {
  buildCookieHeader,
  CANVAS_VERIFY_PROBE_URL,
  normalizeCanvasCookie,
  parseIdentityHtml,
  parseSignInHtml,
  validateCanvasQrUrl
} from './CanvasSessionCookie';

const CANVAS_MOBILE_UA: string =
  'Mozilla/5.0 (Linux; Android 13; SM-G998B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/139.0.0.0 Mobile Safari/537.36';
const CONNECT_TIMEOUT_MS: number = 8000;
const TRANSFER_TIMEOUT_MS: number = 15000;

function decodeBody(response: rcp.Response): string {
  const body = response.body;
  if (body === undefined) {
    return response.toString() ?? '';
  }
  const bytes = new Uint8Array(body);
  try {
    return util.TextDecoder.create('utf-8').decodeToString(bytes);
  } catch (_e) {
    return '';
  }
}

/**
 * 创建完全无状态、禁用自动重定向的独立 RCP 会话（每次请求用完即销毁，杜绝多账号串 Cookie）。
 */
function createEphemeralSession(): rcp.Session {
  const config: rcp.SessionConfiguration = {
    requestConfiguration: {
      transfer: {
        autoRedirect: false,
        timeout: {
          connectMs: CONNECT_TIMEOUT_MS,
          transferMs: TRANSFER_TIMEOUT_MS
        }
      }
    }
  };
  return rcp.createSession(config);
}

/**
 * 验证 `_canvas_middle_session` 有效性，并自动解析姓名与学号。
 */
export async function verifyCanvasCookie(rawCookie: string): Promise<CanvasVerifyResult> {
  const normalized = normalizeCanvasCookie(rawCookie);
  if (normalized === '') {
    return {
      valid: false,
      name: '',
      studentId: '',
      displayName: '',
      message: 'Cookie 格式无效，请粘贴完整的 _canvas_middle_session',
      httpStatus: 0
    };
  }

  const session = createEphemeralSession();
  try {
    const req = new rcp.Request(CANVAS_VERIFY_PROBE_URL, 'GET', {
      'cookie': buildCookieHeader(normalized),
      'user-agent': CANVAS_MOBILE_UA,
      'cache-control': 'no-cache',
      'accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8'
    });
    const resp = await session.fetch(req);
    const html = decodeBody(resp);
    return parseIdentityHtml(resp.statusCode, html);
  } catch (error) {
    const err = error as BusinessError;
    return {
      valid: false,
      name: '',
      studentId: '',
      displayName: '',
      message: `网络请求失败：${err.message ?? JSON.stringify(error)}`,
      httpStatus: 0
    };
  } finally {
    try {
      session.close();
    } catch (_e) {
      // ignore
    }
  }
}

/**
 * 单账号直连 HTTPS GET 签到（无 Cookie 持久化、禁用 3xx 跳转）。
 */
export async function signSingleAccount(qrUrl: string, target: BatchSignTarget): Promise<CanvasSignOutcome> {
  const start = Date.now();
  const parsedUrl = validateCanvasQrUrl(qrUrl);
  if (!parsedUrl.valid) {
    return {
      accountId: target.accountId,
      displayName: target.displayName,
      status: CanvasSignStatus.FAILED,
      message: parsedUrl.errorMessage,
      courseName: '',
      httpStatus: 0,
      elapsedMs: Date.now() - start,
      htmlBody: ''
    };
  }

  const normalizedCookie = normalizeCanvasCookie(target.cookieValue);
  if (normalizedCookie === '') {
    return {
      accountId: target.accountId,
      displayName: target.displayName,
      status: CanvasSignStatus.CREDENTIAL_EXPIRED,
      message: '未配置有效 Cookie，请重新登录或导入',
      courseName: '',
      httpStatus: 0,
      elapsedMs: Date.now() - start,
      htmlBody: ''
    };
  }

  const session = createEphemeralSession();
  try {
    const req = new rcp.Request(parsedUrl.normalizedUrl, 'GET', {
      'cookie': buildCookieHeader(normalizedCookie),
      'user-agent': CANVAS_MOBILE_UA,
      'cache-control': 'no-cache',
      'accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8'
    });
    const resp = await session.fetch(req);
    const html = decodeBody(resp);
    const parsed = parseSignInHtml(resp.statusCode, html);
    return {
      accountId: target.accountId,
      displayName: target.displayName,
      status: parsed.status,
      message: parsed.message,
      courseName: parsed.courseName,
      httpStatus: resp.statusCode,
      elapsedMs: Date.now() - start,
      htmlBody: html
    };
  } catch (error) {
    const err = error as BusinessError;
    return {
      accountId: target.accountId,
      displayName: target.displayName,
      status: CanvasSignStatus.NETWORK_ERROR,
      message: `网络错误：${err.message ?? '连接失败'}`,
      courseName: '',
      httpStatus: 0,
      elapsedMs: Date.now() - start,
      htmlBody: ''
    };
  } finally {
    try {
      session.close();
    } catch (_e) {
      // ignore
    }
  }
}

/**
 * 多账号并发批量签到：每个账号独立隔离会话并发执行，单账号完成后立即通过回调刷新 UI。
 */
export async function signBatchConcurrent(
  qrUrl: string,
  targets: BatchSignTarget[],
  onEachComplete?: (outcome: CanvasSignOutcome) => void
): Promise<CanvasSignOutcome[]> {
  const tasks: Promise<CanvasSignOutcome>[] = targets.map(async (target: BatchSignTarget): Promise<CanvasSignOutcome> => {
    const outcome = await signSingleAccount(qrUrl, target);
    if (onEachComplete !== undefined) {
      onEachComplete(outcome);
    }
    return outcome;
  });
  return Promise.all(tasks);
}
