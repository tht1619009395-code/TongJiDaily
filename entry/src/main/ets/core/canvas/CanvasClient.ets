import { http } from '@kit.NetworkKit';
import { CanvasAccountFull, CanvasSignItemResult, generateId } from '../models/AppModels';

/**
 * 100% 自研同济 Canvas 课堂无状态并发批量签到内核（基于 HarmonyOS @kit.NetworkKit）。
 * - 每个账号独立 HttpRequest、不共享 Cookie、禁止自动重定向，杜绝串号
 * - 100% 兼容 BatchTJ / 同济绳网安卓版 / BatchTJ Web 的 {"users":[...]} JSON 格式
 */
const COOKIE_NAME: string = '_canvas_middle_session';
const CANVAS_UA: string =
  'Mozilla/5.0 (Linux; HarmonyOS 5.1; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36';

export interface QrCheckResult {
  valid: boolean;
  normalizedUrl: string;
  errorMessage: string;
}

export interface CookieVerifyResult {
  ok: boolean;
  message: string;
}

interface RawBatchUser {
  displayName?: string;
  name?: string;
  accessToken?: string;
  cookie?: string;
  groupName?: string;
  pinned?: boolean;
}

interface RawBatchRoot {
  users?: RawBatchUser[];
  accounts?: RawBatchUser[];
}

interface CanvasUserResponse {
  name?: string;
  user_no?: string;
}

export function normalizeCanvasCookie(rawInput: string): string {
  let text = (rawInput || '').trim();
  if (text === '') {
    return '';
  }
  const qMatch = /[?&](?:token|accessToken|cookie)=([^&\s]+)/i.exec(text);
  if (qMatch) {
    try {
      text = decodeURIComponent(qMatch[1]);
    } catch (_e) {
      text = qMatch[1];
    }
  }
  text = text.replace(/^Cookie\s*:\s*/i, '').trim();
  const cMatch = /_canvas_middle_session\s*=\s*([^;\s]+)/.exec(text);
  let val = cMatch ? cMatch[1] : text.split(';')[0].trim();
  if (val.startsWith(`${COOKIE_NAME}=`)) {
    val = val.slice(COOKIE_NAME.length + 1).trim();
  }
  if (val.includes('%25')) {
    val = val
      .replace(/%252B/gi, '%2B')
      .replace(/%252F/gi, '%2F')
      .replace(/%253D/gi, '%3D');
  }
  if (val.includes('+') || val.includes('/') || val.includes('=')) {
    val = val.replace(/\+/g, '%2B').replace(/\//g, '%2F').replace(/=/g, '%3D');
  }
  return val === '' ? '' : `${COOKIE_NAME}=${val}`;
}

export function validateCanvasQrUrl(rawUrl: string): QrCheckResult {
  const url = (rawUrl || '').trim();
  if (!url.startsWith('https://') && !url.startsWith('http://')) {
    return { valid: false, normalizedUrl: '', errorMessage: '非有效的 HTTP/HTTPS 二维码链接' };
  }
  const lower = url.toLowerCase();
  const isTongji = lower.includes('tongji.edu.cn');
  const isRollCall =
    lower.includes('forscan') ||
    lower.includes('rollcall') ||
    lower.includes('checkin') ||
    lower.includes('sign');
  if (!isTongji || !isRollCall) {
    return { valid: false, normalizedUrl: '', errorMessage: '非同济大学 Canvas 课堂签到二维码' };
  }
  return { valid: true, normalizedUrl: url, errorMessage: '' };
}

export function classifySignResponse(httpCode: number, locationHeader: string, htmlBody: string): CanvasSignItemResult {
  const loc = (locationHeader || '').toLowerCase();
  if (httpCode >= 300 && httpCode < 400 && (loc.includes('iam.tongji') || loc.includes('ids.tongji') || loc.includes('login'))) {
    return {
      accountId: '',
      displayName: '',
      status: 'CREDENTIAL_EXPIRED',
      label: '凭证失效',
      positive: false,
      detail: '登录态已过期，请重新获取 Cookie',
      httpCode: httpCode
    };
  }
  const body = htmlBody || '';
  const lower = body.toLowerCase();
  if (body.includes('签到成功') || body.includes('已成功签到')) {
    return { accountId: '', displayName: '', status: 'SUCCESS', label: '签到成功', positive: true, detail: '签到成功', httpCode: httpCode };
  }
  if (body.includes('已经签到') || body.includes('已签到') || body.includes('重复签到') || body.includes('请勿重复')) {
    return { accountId: '', displayName: '', status: 'ALREADY_SIGNED', label: '已签到', positive: true, detail: '此前已完成签到', httpCode: httpCode };
  }
  if (body.includes('二维码已过期') || body.includes('过期') || body.includes('失效') || body.includes('超时')) {
    return { accountId: '', displayName: '', status: 'QR_EXPIRED', label: '二维码过期', positive: false, detail: '二维码已过期，请扫新码', httpCode: httpCode };
  }
  if (body.includes('未选') || body.includes('不在名单') || body.includes('无权限') || body.includes('不是该课程')) {
    return { accountId: '', displayName: '', status: 'NOT_ENROLLED', label: '未选该课', positive: false, detail: '该账号未选修此课程', httpCode: httpCode };
  }
  if (lower.includes('iam.tongji.edu.cn') || lower.includes('ids.tongji.edu.cn') || body.includes('统一身份认证') || httpCode === 401) {
    return { accountId: '', displayName: '', status: 'CREDENTIAL_EXPIRED', label: '凭证失效', positive: false, detail: '凭证已失效，请重新登录', httpCode: httpCode };
  }
  return {
    accountId: '',
    displayName: '',
    status: 'FAILED',
    label: '签到失败',
    positive: false,
    detail: `响应未包含明确成功提示 (HTTP ${httpCode})`,
    httpCode: httpCode
  };
}

export function parseBatchTjAccounts(rawText: string): CanvasAccountFull[] {
  const text = (rawText || '').trim();
  if (text === '') {
    return [];
  }
  const out: CanvasAccountFull[] = [];
  const startIdx = text.search(/[\[{]/);
  if (startIdx >= 0) {
    try {
      const candidate = text.slice(startIdx);
      let list: RawBatchUser[] = [];
      if (candidate.startsWith('[')) {
        list = JSON.parse(candidate) as RawBatchUser[];
      } else {
        const root = JSON.parse(candidate) as RawBatchRoot;
        list = root.users ?? root.accounts ?? [];
      }
      for (let i = 0; i < list.length; i++) {
        const u = list[i];
        if (!u) {
          continue;
        }
        const token = normalizeCanvasCookie(u.accessToken ?? u.cookie ?? '');
        if (token === '') {
          continue;
        }
        const name = (u.displayName ?? u.name ?? `账号 ${i + 1}`).trim();
        out.push({
          id: generateId('ca'),
          displayName: name || `账号 ${i + 1}`,
          groupName: (u.groupName ?? '默认分组').trim() || '默认分组',
          selected: true,
          pinned: Boolean(u.pinned),
          tokenPreview: token.slice(0, 34),
          accessToken: token
        });
      }
    } catch (_e) {
      // fallback below
    }
  }
  if (out.length === 0) {
    const single = normalizeCanvasCookie(text);
    if (single !== '') {
      out.push({
        id: generateId('ca'),
        displayName: '导入账号',
        groupName: '默认分组',
        selected: true,
        pinned: false,
        tokenPreview: single.slice(0, 34),
        accessToken: single
      });
    }
  }
  return out;
}

export function exportBatchTjJson(accounts: CanvasAccountFull[]): string {
  const users: RawBatchUser[] = [];
  for (let i = 0; i < accounts.length; i++) {
    users.push({
      displayName: accounts[i].displayName,
      accessToken: accounts[i].accessToken,
      groupName: accounts[i].groupName
    });
  }
  const root: RawBatchRoot = { users: users };
  return JSON.stringify(root, null, 2);
}

export async function signOneAccount(account: CanvasAccountFull, qrUrl: string): Promise<CanvasSignItemResult> {
  const req = http.createHttp();
  try {
    const resp = await req.request(qrUrl.trim(), {
      method: http.RequestMethod.GET,
      expectDataType: http.HttpDataType.STRING,
      usingCache: false,
      connectTimeout: 12000,
      readTimeout: 15000,
      header: {
        'Cookie': normalizeCanvasCookie(account.accessToken),
        'User-Agent': CANVAS_UA,
        'Accept': 'text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8'
      }
    });
    const headers = resp.header as Record<string, string> | undefined;
    const loc = headers ? (headers['location'] ?? headers['Location'] ?? '') : '';
    const body = typeof resp.result === 'string' ? resp.result : '';
    const classified = classifySignResponse(resp.responseCode, loc, body);
    classified.accountId = account.id;
    classified.displayName = account.displayName;
    return classified;
  } catch (err) {
    const e = err as Error;
    return {
      accountId: account.id,
      displayName: account.displayName,
      status: 'NETWORK_ERROR',
      label: '网络异常',
      positive: false,
      detail: `网络请求失败：${e.message || '请检查网络连接'}`,
      httpCode: 0
    };
  } finally {
    req.destroy();
  }
}

export async function signBatchAccounts(accounts: CanvasAccountFull[], qrUrl: string): Promise<CanvasSignItemResult[]> {
  const tasks: Promise<CanvasSignItemResult>[] = [];
  for (let i = 0; i < accounts.length; i++) {
    tasks.push(signOneAccount(accounts[i], qrUrl));
  }
  return Promise.all(tasks);
}

export async function verifyCanvasCookie(rawCookie: string): Promise<CookieVerifyResult> {
  const cookie = normalizeCanvasCookie(rawCookie);
  if (cookie === '') {
    return { ok: false, message: '无效的 Cookie 格式' };
  }
  const req = http.createHttp();
  try {
    const resp = await req.request('https://courses.tongji.edu.cn/api/users/current', {
      method: http.RequestMethod.GET,
      expectDataType: http.HttpDataType.STRING,
      usingCache: false,
      connectTimeout: 10000,
      readTimeout: 12000,
      header: {
        'Cookie': cookie,
        'User-Agent': CANVAS_UA,
        'Accept': 'application/json'
      }
    });
    if (resp.responseCode >= 200 && resp.responseCode < 300) {
      const body = typeof resp.result === 'string' ? resp.result : '';
      try {
        const u = JSON.parse(body) as CanvasUserResponse;
        if (u.name) {
          return { ok: true, message: u.user_no ? `${u.name} (${u.user_no})` : u.name };
        }
      } catch (_e) {
        // ignore
      }
      return { ok: true, message: '凭证有效' };
    }
    return { ok: false, message: `凭证已失效 (HTTP ${resp.responseCode})` };
  } catch (err) {
    const e = err as Error;
    return { ok: false, message: `校验失败：${e.message || '网络异常'}` };
  } finally {
    req.destroy();
  }
}
