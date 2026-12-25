import { http } from '@kit.NetworkKit';
import { CanvasAccountFull, CanvasSignItemResult, generateId } from '../models/AppModels';

/**
 * 100% 自研同济 Canvas 课堂无状态并发批量签到内核（适配 2026-12 Canvas 升级）。
 * - 适配新版三段式 rollCallToken (<signHistoryId>_<signInState>_<token>) 与末尾斜杠路径
 * - 内置偶发 HTTP 404 {} 阶梯重试（最多 5 次：0 / 80 / 200 / 400 / 750ms）
 * - 补齐完整移动端浏览器头、剥离 script/style 标签、先判统一身份认证防误报二维码过期
 */
const COOKIE_NAME: string = '_canvas_middle_session';
export const CANVAS_LOGIN_PROBE_URL: string =
  'https://canvas.tongji.edu.cn/lms/mobile/forscan?courseCode=117029&rollCallToken=00000000000000000000000000000000_NORMAL_00000000000000000000000000000000';
const CANVAS_UA: string =
  'Mozilla/5.0 (Linux; HarmonyOS 6.0; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/139.0.0.0 Mobile Safari/537.36';
const RETRY_DELAYS_MS: number[] = [0, 80, 200, 400, 750];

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

interface RawHttpReply {
  code: number;
  location: string;
  body: string;
}

function sleepMs(ms: number): Promise<void> {
  return new Promise<void>((resolve) => {
    setTimeout(() => resolve(), ms);
  });
}

function isIntermittentEmpty404(reply: RawHttpReply): boolean {
  if (reply.code !== 404) {
    return false;
  }
  const trimmed = (reply.body || '').trim();
  return trimmed === '{}' || trimmed === '';
}

function extractVisibleText(html: string): string {
  return (html || '')
    .replace(/<script\b[^>]*>[\s\S]*?<\/script>/gi, ' ')
    .replace(/<style\b[^>]*>[\s\S]*?<\/style>/gi, ' ')
    .replace(/<[^>]+>/g, ' ')
    .replace(/&nbsp;|&#160;/gi, ' ')
    .replace(/&amp;/gi, '&')
    .replace(/&lt;/gi, '<')
    .replace(/&gt;/gi, '>')
    .replace(/&quot;/gi, '"')
    .replace(/&#39;/gi, "'")
    .replace(/\s+/g, ' ')
    .trim();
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
    lower.includes('/lms/mobile/forscan') ||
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
  const rawBody = htmlBody || '';
  const rawLower = rawBody.toLowerCase();

  // 1. 优先识别登录态失效 / 统一身份认证重定向（防止把登录页里的「失效」误判为二维码过期）
  if (
    (httpCode >= 300 && httpCode < 400 && (loc.includes('iam.tongji') || loc.includes('ids.tongji') || loc.includes('oauth2') || loc.includes('login'))) ||
    httpCode === 401 ||
    httpCode === 403 ||
    rawLower.includes('iam.tongji.edu.cn') ||
    rawLower.includes('ids.tongji.edu.cn') ||
    rawBody.includes('统一身份认证')
  ) {
    return {
      accountId: '',
      displayName: '',
      status: 'CREDENTIAL_EXPIRED',
      label: '凭证失效',
      positive: false,
      detail: 'Canvas 登录态已过期，请重新获取 Cookie',
      httpCode: httpCode
    };
  }

  // 2. 偶发 404 {} 未恢复
  if (httpCode === 404 && (rawBody.trim() === '{}' || rawBody.trim() === '')) {
    return {
      accountId: '',
      displayName: '',
      status: 'FAILED',
      label: '节点404',
      positive: false,
      detail: 'Canvas 服务端连续返回 HTTP 404 {}，请重试',
      httpCode: httpCode
    };
  }

  // 3. 剥离 <script>/<style> 后提取纯可见文本再匹配业务状态
  const text = extractVisibleText(rawBody);
  const courseMatch = /签到课程\s*[:：]\s*([^\s]+)/.exec(text);
  const courseTag = (courseMatch && courseMatch[1] !== '无') ? `（${courseMatch[1]}）` : '';

  if (text.includes('已签过') || text.includes('已签到过') || text.includes('已经签到') || text.includes('已签到') || text.includes('重复签到') || text.includes('请勿重复')) {
    return { accountId: '', displayName: '', status: 'ALREADY_SIGNED', label: '已签到', positive: true, detail: `此前已完成签到${courseTag}`, httpCode: httpCode };
  }
  if (text.includes('二维码已过期') || text.includes('二维码过期') || text.includes('二维码已失效') || text.includes('二维码失效')) {
    return { accountId: '', displayName: '', status: 'QR_EXPIRED', label: '二维码过期', positive: false, detail: `动态二维码已过期，请对准大屏重新扫码${courseTag}`, httpCode: httpCode };
  }
  if (text.includes('未加入此课程') || text.includes('未选') || text.includes('不在名单') || text.includes('无权限') || text.includes('不是该课程')) {
    return { accountId: '', displayName: '', status: 'NOT_ENROLLED', label: '未选该课', positive: false, detail: `该账号未加入此课程${courseTag}`, httpCode: httpCode };
  }
  if (text.includes('签到超时')) {
    return { accountId: '', displayName: '', status: 'QR_EXPIRED', label: '签到超时', positive: false, detail: `本次点名已超时结束${courseTag}`, httpCode: httpCode };
  }
  if (text.includes('签到成功') || text.includes('已成功签到')) {
    return { accountId: '', displayName: '', status: 'SUCCESS', label: '签到成功', positive: true, detail: `签到成功${courseTag}`, httpCode: httpCode };
  }
  if (text.includes('签到失败')) {
    const reasonM = /签到失败\s*[:：]\s*([^\s<,，。;；!！]+)/.exec(text);
    const reason = reasonM ? reasonM[1] : '请重试';
    return { accountId: '', displayName: '', status: 'FAILED', label: '签到失败', positive: false, detail: `签到失败：${reason}${courseTag}`, httpCode: httpCode };
  }

  const snippet = text.slice(0, 64);
  return {
    accountId: '',
    displayName: '',
    status: 'FAILED',
    label: `异常(${httpCode})`,
    positive: false,
    detail: snippet !== '' ? `HTTP ${httpCode}：${snippet}` : `未识别响应 (HTTP ${httpCode})`,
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

async function requestCanvasOnce(url: string, cookie: string): Promise<RawHttpReply> {
  const req = http.createHttp();
  try {
    const resp = await req.request(url, {
      method: http.RequestMethod.GET,
      expectDataType: http.HttpDataType.STRING,
      usingCache: false,
      connectTimeout: 8000,
      readTimeout: 10000,
      header: {
        'Cookie': cookie,
        'User-Agent': CANVAS_UA,
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
        'Cache-Control': 'no-cache',
        'Pragma': 'no-cache',
        'Upgrade-Insecure-Requests': '1'
      }
    });
    const headers = resp.header as Record<string, string> | undefined;
    const loc = headers ? (headers['location'] ?? headers['Location'] ?? '') : '';
    const body = typeof resp.result === 'string' ? resp.result : '';
    return { code: resp.responseCode, location: loc, body: body };
  } finally {
    req.destroy();
  }
}

async function requestWith404Retry(url: string, cookie: string): Promise<RawHttpReply> {
  let lastReply: RawHttpReply = { code: 404, location: '', body: '{}' };
  for (let i = 0; i < RETRY_DELAYS_MS.length; i++) {
    if (RETRY_DELAYS_MS[i] > 0) {
      await sleepMs(RETRY_DELAYS_MS[i]);
    }
    const reply = await requestCanvasOnce(url, cookie);
    lastReply = reply;
    if (!isIntermittentEmpty404(reply)) {
      return reply;
    }
  }
  return lastReply;
}

export async function signOneAccount(account: CanvasAccountFull, qrUrl: string): Promise<CanvasSignItemResult> {
  const cookie = normalizeCanvasCookie(account.accessToken);
  if (cookie === '') {
    return {
      accountId: account.id,
      displayName: account.displayName,
      status: 'CREDENTIAL_EXPIRED',
      label: '凭证为空',
      positive: false,
      detail: '无效的 _canvas_middle_session',
      httpCode: 0
    };
  }
  try {
    const reply = await requestWith404Retry(qrUrl.trim(), cookie);
    const classified = classifySignResponse(reply.code, reply.location, reply.body);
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
  }
}

export async function signBatchAccounts(accounts: CanvasAccountFull[], qrUrl: string): Promise<CanvasSignItemResult[]> {
  const tasks: Promise<CanvasSignItemResult>[] = [];
  for (let i = 0; i < accounts.length; i++) {
    tasks.push(signOneAccount(accounts[i], qrUrl));
  }
  return Promise.all(tasks);
}

/**
 * 使用新版三段式 rollCallToken 探针 + 偶发 404 自动重试校验 Canvas Cookie，
 * 准确提取「签到人员」与「学号/工号」。
 */
export async function verifyCanvasCookie(rawCookie: string): Promise<CookieVerifyResult> {
  const cookie = normalizeCanvasCookie(rawCookie);
  if (cookie === '') {
    return { ok: false, message: '无效的 Cookie 格式' };
  }
  try {
    const reply = await requestWith404Retry(CANVAS_LOGIN_PROBE_URL, cookie);
    const loc = reply.location.toLowerCase();
    const rawLower = reply.body.toLowerCase();
    if (
      (reply.code >= 300 && reply.code < 400 && (loc.includes('iam.tongji') || loc.includes('ids.tongji') || loc.includes('oauth2'))) ||
      reply.code === 401 ||
      reply.code === 403 ||
      rawLower.includes('iam.tongji.edu.cn') ||
      rawLower.includes('ids.tongji.edu.cn') ||
      reply.body.includes('统一身份认证')
    ) {
      return { ok: false, message: '凭证已失效，请重新登录抓 Cookie' };
    }
    if (reply.code >= 200 && reply.code < 300) {
      const text = extractVisibleText(reply.body);
      const nameM = /签到人员\s*[:：]\s*([^\s<&"'，,;；]+)/.exec(text);
      const idM = /学号\s*\/\s*工号\s*[:：]\s*([0-9A-Za-z]{4,20})/.exec(text);
      if (nameM && idM) {
        return { ok: true, message: `${nameM[1]} (${idM[1]})` };
      }
      if (nameM) {
        return { ok: true, message: nameM[1] };
      }
      if (text.includes('二维码') || text.includes('签到')) {
        return { ok: true, message: '凭证有效' };
      }
    }
    if (isIntermittentEmpty404(reply)) {
      return { ok: false, message: 'Canvas 节点持续返回 404 {}，请稍后再试' };
    }
    return { ok: false, message: `凭证校验失败 (HTTP ${reply.code})` };
  } catch (err) {
    const e = err as Error;
    return { ok: false, message: `校验失败：${e.message || '网络异常'}` };
  }
}
