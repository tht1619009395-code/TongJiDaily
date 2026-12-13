import { CanvasSignStatus, CanvasVerifyResult } from './CanvasModels';

/**
 * 同济大学 Canvas 课堂签到协议常量、Cookie 规范化、二维码 URL 校验与 HTML 解析器。
 * 逻辑对齐 TongJi_Canvas (Android SignInClient.kt / CredentialVerifier.kt 与 iOS CanvasSessionCookie.swift)。
 */

export const CANVAS_COOKIE_NAME: string = '_canvas_middle_session';
export const CANVAS_HOST: string = 'canvas.tongji.edu.cn';
export const CANVAS_FORSCAN_PATH: string = '/lms/mobile/forscan';
export const CANVAS_LOGIN_BOOTSTRAP_URL: string =
  'https://canvas.tongji.edu.cn/lms/mobile/forscan?courseCode=2333&rollCallToken=2333';
export const CANVAS_VERIFY_PROBE_URL: string =
  'https://canvas.tongji.edu.cn/lms/mobile/forscan?courseCode=117029&rollCallToken=0000000000';
export const CANVAS_WEB_SHARE_BASE: string = 'https://handsome.eu.org/canvas/index.html';

export interface ParsedQrUrl {
  valid: boolean;
  normalizedUrl: string;
  courseCode: string;
  rollCallToken: string;
  errorMessage: string;
}

export interface ParsedSignInHtml {
  status: CanvasSignStatus;
  message: string;
  courseName: string;
}

function extractRawQueryParam(urlStr: string, key: string): string {
  const qIndex = urlStr.indexOf('?');
  if (qIndex < 0) {
    return '';
  }
  const hashIndex = urlStr.indexOf('#', qIndex);
  const query = hashIndex < 0 ? urlStr.substring(qIndex + 1) : urlStr.substring(qIndex + 1, hashIndex);
  const parts = query.split('&');
  for (let i = 0; i < parts.length; i++) {
    const eq = parts[i].indexOf('=');
    if (eq <= 0) {
      continue;
    }
    const name = parts[i].substring(0, eq).trim();
    if (name === key) {
      return parts[i].substring(eq + 1).trim();
    }
  }
  return '';
}

function extractCookieTokenFromHeader(input: string): string {
  let text = input.trim();
  if (/^cookie\s*:/i.test(text)) {
    text = text.replace(/^cookie\s*:/i, '').trim();
  }
  const segments = text.split(';');
  for (let i = 0; i < segments.length; i++) {
    const seg = segments[i].trim();
    if (seg === '') {
      continue;
    }
    const eq = seg.indexOf('=');
    if (eq > 0) {
      const k = seg.substring(0, eq).trim();
      if (k === CANVAS_COOKIE_NAME) {
        return seg.substring(eq + 1).trim();
      }
    }
  }
  const prefix = `${CANVAS_COOKIE_NAME}=`;
  const idx = text.indexOf(prefix);
  if (idx >= 0) {
    const after = text.substring(idx + prefix.length);
    const semi = after.indexOf(';');
    return (semi >= 0 ? after.substring(0, semi) : after).trim();
  }
  // 裸值（含 Base64 末尾 = / == 填充）：不含分号且等号仅出现在末尾填充位
  if (text.indexOf(';') < 0 && /^[^=\s]+={0,2}$/.test(text)) {
    return text;
  }
  return '';
}

/**
 * 规范化 `_canvas_middle_session` 值：
 * 1. 支持直接粘贴裸值、`Cookie: _canvas_middle_session=...`、多 Cookie 串、或 `handsome.eu.org` 分享链接；
 * 2. 解除重复百分号编码（如 `%252B` -> `%2B`），并将 `+`、`/`、`=` 规范编码为 `%2B`、`%2F`、`%3D`；
 * 3. 非法或空值返回空串。
 */
export function normalizeCanvasCookie(rawInput: string): string {
  const trimmed = rawInput.trim();
  if (trimmed === '') {
    return '';
  }

  let candidate = '';
  if (/^https?:\/\//i.test(trimmed)) {
    candidate = extractRawQueryParam(trimmed, CANVAS_COOKIE_NAME);
  } else {
    candidate = extractCookieTokenFromHeader(trimmed);
  }

  candidate = candidate.trim().replace(/^["']|["']$/g, '');
  if (candidate === '') {
    return '';
  }

  // 解除多层 %25xx 编码（最多 3 层，防止死循环）
  for (let i = 0; i < 3; i++) {
    if (!/%25[0-9a-fA-F]{2}/.test(candidate)) {
      break;
    }
    candidate = candidate.replace(/%25([0-9a-fA-F]{2})/g, '%$1');
  }

  // 统一把 Base64 符号规范化为大写百分号编码（Canvas 服务端期望格式）
  candidate = candidate
    .replace(/\+/g, '%2B')
    .replace(/\//g, '%2F')
    .replace(/=/g, '%3D')
    .replace(/%2b/g, '%2B')
    .replace(/%2f/g, '%2F')
    .replace(/%3d/g, '%3D');

  // 基本字符集校验：仅允许可见 ASCII（不含空白或控制字符）
  if (!/^[A-Za-z0-9._~%\-]{8,}$/.test(candidate)) {
    return '';
  }
  return candidate;
}

export function buildCookieHeader(normalizedValue: string): string {
  return `${CANVAS_COOKIE_NAME}=${normalizedValue}`;
}

export function buildWebShareUrl(normalizedValue: string): string {
  return `${CANVAS_WEB_SHARE_BASE}?${CANVAS_COOKIE_NAME}=${normalizedValue}`;
}

export function maskCookieValue(val: string): string {
  if (val.length <= 16) {
    return '********';
  }
  return `${val.substring(0, 8)}...${val.substring(val.length - 8)}`;
}

/**
 * 校验同济 Canvas 课堂签到二维码链接：
 * 要求 https://canvas.tongji.edu.cn/lms/mobile/forscan（允许尾斜杠）且包含非空 courseCode 与 rollCallToken。
 */
export function validateCanvasQrUrl(rawUrl: string): ParsedQrUrl {
  const trimmed = rawUrl.trim();
  if (trimmed === '') {
    return { valid: false, normalizedUrl: '', courseCode: '', rollCallToken: '', errorMessage: '签到链接为空' };
  }
  const match = /^(https?):\/\/([^/?#]+)(\/[^?#]*)?(\?[^#]*)?(?:#.*)?$/i.exec(trimmed);
  if (match === null) {
    return { valid: false, normalizedUrl: '', courseCode: '', rollCallToken: '', errorMessage: '不是有效的网址格式' };
  }
  const scheme = match[1].toLowerCase();
  const host = match[2].toLowerCase();
  const path = (match[3] ?? '').replace(/\/+$/, '');

  if (scheme !== 'https') {
    return { valid: false, normalizedUrl: '', courseCode: '', rollCallToken: '', errorMessage: '仅支持 HTTPS 同济 Canvas 签到链接' };
  }
  if (host !== CANVAS_HOST) {
    return { valid: false, normalizedUrl: '', courseCode: '', rollCallToken: '', errorMessage: `非同济 Canvas 域名：${host}` };
  }
  if (path !== CANVAS_FORSCAN_PATH) {
    return { valid: false, normalizedUrl: '', courseCode: '', rollCallToken: '', errorMessage: '非课堂扫码签到路径' };
  }

  const courseCode = extractRawQueryParam(trimmed, 'courseCode');
  const rollCallToken = extractRawQueryParam(trimmed, 'rollCallToken');
  if (courseCode === '' || rollCallToken === '') {
    return {
      valid: false,
      normalizedUrl: '',
      courseCode: courseCode,
      rollCallToken: rollCallToken,
      errorMessage: '二维码缺少 courseCode 或 rollCallToken 参数'
    };
  }

  const normalizedUrl = `https://${CANVAS_HOST}${CANVAS_FORSCAN_PATH}?courseCode=${courseCode}&rollCallToken=${rollCallToken}`;
  return {
    valid: true,
    normalizedUrl: normalizedUrl,
    courseCode: courseCode,
    rollCallToken: rollCallToken,
    errorMessage: ''
  };
}

/** 去除 script/style 与 HTML 标签并还原常见实体，返回纯文本用于正则解析 */
export function stripHtmlToText(html: string): string {
  return html
    .replace(/<script[\s\S]*?<\/script>/gi, ' ')
    .replace(/<style[\s\S]*?<\/style>/gi, ' ')
    .replace(/<[^>]+>/g, ' ')
    .replace(/&nbsp;/gi, ' ')
    .replace(/&amp;/gi, '&')
    .replace(/&lt;/gi, '<')
    .replace(/&gt;/gi, '>')
    .replace(/&quot;/gi, '"')
    .replace(/\s+/g, ' ')
    .trim();
}

/**
 * 解析同济 Canvas 签到返回的 HTTP 状态与 HTML 正文。
 */
export function parseSignInHtml(httpStatus: number, html: string): ParsedSignInHtml {
  if ((httpStatus >= 300 && httpStatus < 400) || httpStatus === 401 || httpStatus === 403) {
    return {
      status: CanvasSignStatus.CREDENTIAL_EXPIRED,
      message: '登录已失效，请重新导入账号',
      courseName: ''
    };
  }
  if (httpStatus < 200 || httpStatus >= 300) {
    return {
      status: CanvasSignStatus.FAILED,
      message: `HTTP ${httpStatus}`,
      courseName: ''
    };
  }

  const plain = stripHtmlToText(html);
  let courseName = '';
  const courseMatch = /签到课程\s*[:：]\s*([^\s]+)/.exec(plain);
  if (courseMatch !== null && courseMatch[1] !== '无') {
    courseName = courseMatch[1].trim();
  }

  const alreadyKeywords: string[] = ['已签过', '已签到过', '已经签到', '重复签到'];
  for (let i = 0; i < alreadyKeywords.length; i++) {
    if (plain.includes(alreadyKeywords[i])) {
      return { status: CanvasSignStatus.ALREADY_SIGNED, message: '已签到（请勿重复签到）', courseName: courseName };
    }
  }
  if (plain.includes('二维码已过期') || plain.includes('二维码已失效')) {
    return { status: CanvasSignStatus.QR_EXPIRED, message: '二维码已过期，请重新扫码', courseName: courseName };
  }
  if (plain.includes('签到超时')) {
    return { status: CanvasSignStatus.FAILED, message: '签到超时', courseName: courseName };
  }
  if (plain.includes('未加入此课程')) {
    return { status: CanvasSignStatus.NOT_ENROLLED, message: '未加入此课程', courseName: courseName };
  }
  if (plain.includes('未知错误')) {
    return { status: CanvasSignStatus.FAILED, message: 'Canvas 返回未知错误', courseName: courseName };
  }
  if (plain.includes('签到失败')) {
    const reasonMatch = /签到失败\s*[:：]\s*([^\s<]+)/.exec(plain);
    const reason = reasonMatch !== null ? reasonMatch[1] : '请展开页面查看详情';
    return { status: CanvasSignStatus.FAILED, message: `签到失败：${reason}`, courseName: courseName };
  }
  if (plain.includes('签到成功')) {
    return { status: CanvasSignStatus.SUCCESS, message: '签到成功', courseName: courseName };
  }

  return { status: CanvasSignStatus.FAILED, message: '未识别的签到结果', courseName: courseName };
}

/**
 * 解析探针页面返回的身份信息（姓名与学号/工号）。
 */
export function parseIdentityHtml(httpStatus: number, html: string): CanvasVerifyResult {
  if ((httpStatus >= 300 && httpStatus < 400) || httpStatus === 401 || httpStatus === 403) {
    return {
      valid: false,
      name: '',
      studentId: '',
      displayName: '',
      message: 'Cookie 已过期或无效（已触发登录跳转）',
      httpStatus: httpStatus
    };
  }
  if (httpStatus < 200 || httpStatus >= 300) {
    return {
      valid: false,
      name: '',
      studentId: '',
      displayName: '',
      message: `校验失败：HTTP ${httpStatus}`,
      httpStatus: httpStatus
    };
  }

  const plain = stripHtmlToText(html);
  const nameMatch = /签到人员\s*[:：]\s*([^\s<&"'，,;；]+)/.exec(plain);
  const idMatch = /学号\s*\/\s*工号\s*[:：]\s*([0-9A-Za-z]{4,20})/.exec(plain);

  const name = nameMatch !== null ? nameMatch[1].trim() : '';
  const studentId = idMatch !== null ? idMatch[1].trim() : '';

  if (name === '' && studentId === '') {
    return {
      valid: false,
      name: '',
      studentId: '',
      displayName: '',
      message: '未能从 Canvas 页面识别身份信息，请确认 Cookie 是否完整',
      httpStatus: httpStatus
    };
  }

  const displayName = name !== '' && studentId !== ''
    ? `${name}(${studentId})`
    : (name !== '' ? name : studentId);

  return {
    valid: true,
    name: name,
    studentId: studentId,
    displayName: displayName,
    message: `验证通过：${displayName}`,
    httpStatus: httpStatus
  };
}
