import { CanvasAccount, CanvasCourseGroup } from './CanvasModels';
import { buildCookieHeader, normalizeCanvasCookie } from './CanvasSessionCookie';
import canvasAccountStore from './CanvasAccountStore';
import { verifyCanvasCookie } from './CanvasSignInClient';

/**
 * 100% 兼容 Android / iOS 版 BatchTJ（TongJi_Canvas）的导入/导出编解码器：
 * 1. 标准对象格式：
 *    {
 *      "users": [{ "displayName": "张三(2150000)", "accessToken": "_canvas_middle_session=..." }],
 *      "courses": [{ "name": "高等数学", "members": ["张三(2150000)"] }]
 *    }
 * 2. 旧版数组格式：[{ "displayName"|"name", "accessToken"|"token" }]
 * 3. 单条账号对象格式：{ "displayName": "...", "accessToken": "..." }
 * 4. 容错提取：自动去除 UTF-8 BOM 与聊天转发文本前后杂项，并支持单条 handsome.eu.org 分享链接。
 */

export interface TransferUserEntry {
  displayName?: string;
  name?: string;
  accessToken?: string;
  token?: string;
  cookie?: string;
}

export interface TransferCourseEntry {
  name?: string;
  members?: string[];
}

export interface TransferPayload {
  users?: TransferUserEntry[];
  courses?: TransferCourseEntry[];
  displayName?: string;
  name?: string;
  accessToken?: string;
  token?: string;
  cookie?: string;
}

export interface DecodedBatchUser {
  displayName: string;
  cookieValue: string;
  studentId: string;
}

export interface DecodedBatchCourse {
  name: string;
  members: string[];
}

export interface BatchTjPreview {
  valid: boolean;
  users: DecodedBatchUser[];
  courses: DecodedBatchCourse[];
  skippedUsers: number;
  errorMessage: string;
}

export interface TransferImportSummary {
  addedUsers: number;
  updatedUsers: number;
  importedUsers: number;
  skippedUsers: number;
  failedVerifyUsers: number;
  importedCourses: number;
  errorMessage: string;
}

export interface TransferExportStats {
  json: string;
  accountCount: number;
  courseCount: number;
  skippedEmptyAccounts: number;
}

function extractStudentIdFromName(name: string): string {
  const parenMatch = /\(([0-9A-Za-z]{4,20})\)$/.exec(name);
  if (parenMatch !== null) {
    return parenMatch[1];
  }
  const leadingMatch = /^([0-9]{5,12})\s+/.exec(name);
  if (leadingMatch !== null) {
    return leadingMatch[1];
  }
  return '';
}

/** 清理 BOM 与聊天转发时夹带的前后说明文字，提取核心 JSON 片段 */
export function extractJsonSubstring(rawInput: string): string {
  const cleaned = rawInput.replace(/^\uFEFF/, '').trim();
  if (cleaned === '') {
    return '';
  }
  if (cleaned.startsWith('{') || cleaned.startsWith('[')) {
    return cleaned;
  }
  const objStart = cleaned.indexOf('{');
  const objEnd = cleaned.lastIndexOf('}');
  if (objStart >= 0 && objEnd > objStart) {
    return cleaned.substring(objStart, objEnd + 1);
  }
  const arrStart = cleaned.indexOf('[');
  const arrEnd = cleaned.lastIndexOf(']');
  if (arrStart >= 0 && arrEnd > arrStart) {
    return cleaned.substring(arrStart, arrEnd + 1);
  }
  return cleaned;
}

export function serializeCanvasTransfer(
  accounts: CanvasAccount[],
  courses: CanvasCourseGroup[],
  cookieLookup: (accountId: string) => string
): string {
  return exportTransferWithStats(accounts, courses, cookieLookup).json;
}

export function exportTransferWithStats(
  accounts: CanvasAccount[],
  courses: CanvasCourseGroup[],
  cookieLookup: (accountId: string) => string
): TransferExportStats {
  const nameById: Map<string, string> = new Map();
  const users: TransferUserEntry[] = [];
  let skippedEmptyAccounts = 0;

  for (let i = 0; i < accounts.length; i++) {
    const acc = accounts[i];
    const cookie = normalizeCanvasCookie(cookieLookup(acc.id));
    if (cookie === '') {
      skippedEmptyAccounts++;
      continue;
    }
    nameById.set(acc.id, acc.displayName);
    const entry: TransferUserEntry = {
      displayName: acc.displayName,
      accessToken: buildCookieHeader(cookie)
    };
    users.push(entry);
  }

  const courseEntries: TransferCourseEntry[] = [];
  for (let i = 0; i < courses.length; i++) {
    const crs = courses[i];
    const members: string[] = [];
    for (let j = 0; j < crs.memberIds.length; j++) {
      const mName = nameById.get(crs.memberIds[j]);
      if (mName !== undefined) {
        members.push(mName);
      }
    }
    const cEntry: TransferCourseEntry = {
      name: crs.name,
      members: members
    };
    courseEntries.push(cEntry);
  }

  const payload: TransferPayload = courseEntries.length > 0
    ? { users: users, courses: courseEntries }
    : { users: users };

  return {
    json: JSON.stringify(payload, null, 2),
    accountCount: users.length,
    courseCount: courseEntries.length,
    skippedEmptyAccounts: skippedEmptyAccounts
  };
}

export function exportCurrentStoreWithStats(): TransferExportStats {
  return exportTransferWithStats(
    canvasAccountStore.listAccounts(),
    canvasAccountStore.listCourses(),
    (accountId: string): string => canvasAccountStore.getCookie(accountId)
  );
}

export function exportCurrentStoreToJson(): string {
  return exportCurrentStoreWithStats().json;
}

/**
 * 解析并预览 BatchTJ 导出的文本（纯函数，不修改存储）。
 */
export function parseBatchTjBackup(rawText: string): BatchTjPreview {
  const trimmed = rawText.replace(/^\uFEFF/, '').trim();
  if (trimmed === '') {
    return { valid: false, users: [], courses: [], skippedUsers: 0, errorMessage: '导入内容为空' };
  }

  // 兼容直接粘贴单条 BatchTJ Web 分享链接或裸 Cookie
  const singleCookie = normalizeCanvasCookie(trimmed);
  if (!trimmed.includes('{') && !trimmed.includes('[') && singleCookie !== '') {
    return {
      valid: true,
      users: [{ displayName: 'BatchTJ 导入账号', cookieValue: singleCookie, studentId: '' }],
      courses: [],
      skippedUsers: 0,
      errorMessage: ''
    };
  }

  const jsonCandidate = extractJsonSubstring(trimmed);
  let parsed: Object;
  try {
    parsed = JSON.parse(jsonCandidate) as Object;
  } catch (_e) {
    return {
      valid: false,
      users: [],
      courses: [],
      skippedUsers: 0,
      errorMessage: '未识别到合法的 BatchTJ JSON 格式，请确认完整复制了导出内容'
    };
  }

  let rawUsers: TransferUserEntry[] = [];
  let rawCourses: TransferCourseEntry[] = [];

  if (Array.isArray(parsed)) {
    rawUsers = parsed as TransferUserEntry[];
  } else if (typeof parsed === 'object' && parsed !== null) {
    const obj = parsed as TransferPayload;
    if (Array.isArray(obj.users) || Array.isArray(obj.courses)) {
      rawUsers = Array.isArray(obj.users) ? obj.users : [];
      rawCourses = Array.isArray(obj.courses) ? obj.courses : [];
    } else if (obj.accessToken !== undefined || obj.token !== undefined || obj.cookie !== undefined) {
      rawUsers = [{
        displayName: obj.displayName,
        name: obj.name,
        accessToken: obj.accessToken,
        token: obj.token,
        cookie: obj.cookie
      }];
    } else {
      return {
        valid: false,
        users: [],
        courses: [],
        skippedUsers: 0,
        errorMessage: 'JSON 中缺少 users 或 courses 字段'
      };
    }
  } else {
    return {
      valid: false,
      users: [],
      courses: [],
      skippedUsers: 0,
      errorMessage: 'JSON 顶层结构不受支持'
    };
  }

  const users: DecodedBatchUser[] = [];
  let skippedUsers = 0;

  for (let i = 0; i < rawUsers.length; i++) {
    const u = rawUsers[i];
    if (u === null || u === undefined || typeof u !== 'object') {
      skippedUsers++;
      continue;
    }
    const name = (u.displayName ?? u.name ?? '').trim();
    const rawToken = (u.accessToken ?? u.token ?? u.cookie ?? '').trim();
    const normalized = normalizeCanvasCookie(rawToken);
    if (normalized === '') {
      skippedUsers++;
      continue;
    }
    users.push({
      displayName: name !== '' ? name : `导入账号 ${users.length + 1}`,
      cookieValue: normalized,
      studentId: extractStudentIdFromName(name)
    });
  }

  const courses: DecodedBatchCourse[] = [];
  for (let i = 0; i < rawCourses.length; i++) {
    const c = rawCourses[i];
    if (c === null || c === undefined || typeof c !== 'object') {
      continue;
    }
    const cName = (c.name ?? '').trim();
    if (cName === '') {
      continue;
    }
    const members: string[] = [];
    if (Array.isArray(c.members)) {
      for (let j = 0; j < c.members.length; j++) {
        const m = (c.members[j] ?? '').trim();
        if (m !== '' && !members.includes(m)) {
          members.push(m);
        }
      }
    }
    courses.push({ name: cName, members: members });
  }

  if (users.length === 0 && courses.length === 0) {
    return {
      valid: false,
      users: [],
      courses: [],
      skippedUsers: skippedUsers,
      errorMessage: '未在导出内容中识别到有效的 Canvas 账号或课程分组'
    };
  }

  return {
    valid: true,
    users: users,
    courses: courses,
    skippedUsers: skippedUsers,
    errorMessage: ''
  };
}

/** 兼容旧版同步离线导入调用 */
export function importJsonIntoStore(rawJson: string): TransferImportSummary {
  const preview = parseBatchTjBackup(rawJson);
  if (!preview.valid) {
    return {
      addedUsers: 0,
      updatedUsers: 0,
      importedUsers: 0,
      skippedUsers: preview.skippedUsers,
      failedVerifyUsers: 0,
      importedCourses: 0,
      errorMessage: preview.errorMessage
    };
  }
  return applyDecodedBackup(preview.users, preview.courses, preview.skippedUsers, 0, false);
}

/**
 * 从 BatchTJ 导出内容导入账号（支持可选并发在线校验 Cookie，并自动补全 姓名(学号)）。
 */
export async function importBatchTjWithOptions(
  rawText: string,
  verifyOnline: boolean
): Promise<TransferImportSummary> {
  const preview = parseBatchTjBackup(rawText);
  if (!preview.valid) {
    return {
      addedUsers: 0,
      updatedUsers: 0,
      importedUsers: 0,
      skippedUsers: preview.skippedUsers,
      failedVerifyUsers: 0,
      importedCourses: 0,
      errorMessage: preview.errorMessage
    };
  }

  if (!verifyOnline) {
    return applyDecodedBackup(preview.users, preview.courses, preview.skippedUsers, 0, false);
  }

  const verifiedUsers: DecodedBatchUser[] = [];
  const aliasToFinalName: Map<string, string> = new Map();
  let failedVerify = 0;

  const checks = preview.users.map(async (u: DecodedBatchUser): Promise<void> => {
    const res = await verifyCanvasCookie(u.cookieValue);
    if (res.valid) {
      const finalName = res.displayName !== '' ? res.displayName : u.displayName;
      verifiedUsers.push({
        displayName: finalName,
        cookieValue: u.cookieValue,
        studentId: res.studentId !== '' ? res.studentId : u.studentId
      });
      aliasToFinalName.set(u.displayName, finalName);
    } else {
      failedVerify++;
    }
  });
  await Promise.all(checks);

  // 把课程分组中旧的显示名映射到校验后的正式显示名
  const remappedCourses: DecodedBatchCourse[] = preview.courses.map((c: DecodedBatchCourse): DecodedBatchCourse => ({
    name: c.name,
    members: c.members.map((m: string): string => aliasToFinalName.get(m) ?? m)
  }));

  if (verifiedUsers.length === 0 && remappedCourses.length === 0) {
    return {
      addedUsers: 0,
      updatedUsers: 0,
      importedUsers: 0,
      skippedUsers: preview.skippedUsers,
      failedVerifyUsers: failedVerify,
      importedCourses: 0,
      errorMessage: `在线校验未通过（${failedVerify} 个账号 Cookie 已失效或网络异常），可关闭“在线校验”先离线导入`
    };
  }

  return applyDecodedBackup(verifiedUsers, remappedCourses, preview.skippedUsers, failedVerify, true);
}

function applyDecodedBackup(
  users: DecodedBatchUser[],
  courses: DecodedBatchCourse[],
  skippedUsers: number,
  failedVerifyUsers: number,
  verified: boolean
): TransferImportSummary {
  let addedUsers = 0;
  let updatedUsers = 0;
  const idByName: Map<string, string> = new Map();

  for (let i = 0; i < users.length; i++) {
    const u = users[i];
    const existed = canvasAccountStore.hasMatchingAccount(u.displayName, u.cookieValue, u.studentId);
    const saved = canvasAccountStore.addOrUpdateAccount(u.displayName, u.cookieValue, u.studentId, verified);
    if (existed) {
      updatedUsers++;
    } else {
      addedUsers++;
    }
    idByName.set(saved.displayName, saved.id);
    idByName.set(u.displayName, saved.id);
  }

  const allAccounts = canvasAccountStore.listAccounts();
  for (let i = 0; i < allAccounts.length; i++) {
    if (!idByName.has(allAccounts[i].displayName)) {
      idByName.set(allAccounts[i].displayName, allAccounts[i].id);
    }
  }

  let importedCourses = 0;
  for (let i = 0; i < courses.length; i++) {
    const crs = courses[i];
    const memberIds: string[] = [];
    for (let j = 0; j < crs.members.length; j++) {
      const matchedId = idByName.get(crs.members[j]);
      if (matchedId !== undefined && !memberIds.includes(matchedId)) {
        memberIds.push(matchedId);
      }
    }
    canvasAccountStore.mergeCourseMembers(crs.name, memberIds);
    importedCourses++;
  }

  return {
    addedUsers: addedUsers,
    updatedUsers: updatedUsers,
    importedUsers: addedUsers + updatedUsers,
    skippedUsers: skippedUsers,
    failedVerifyUsers: failedVerifyUsers,
    importedCourses: importedCourses,
    errorMessage: ''
  };
}

export function formatImportSummaryText(s: TransferImportSummary): string {
  const parts: string[] = [];
  if (s.addedUsers > 0) {
    parts.push(`新增 ${s.addedUsers} 个账号`);
  }
  if (s.updatedUsers > 0) {
    parts.push(`更新 ${s.updatedUsers} 个账号`);
  }
  if (s.importedCourses > 0) {
    parts.push(`合并 ${s.importedCourses} 个课程分组`);
  }
  if (s.skippedUsers > 0) {
    parts.push(`跳过 ${s.skippedUsers} 个无效项`);
  }
  if (s.failedVerifyUsers > 0) {
    parts.push(`${s.failedVerifyUsers} 个校验未通过`);
  }
  return parts.length > 0 ? parts.join('，') : '未导入任何新数据';
}
