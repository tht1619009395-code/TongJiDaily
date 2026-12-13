import { CanvasAccount, CanvasCourseGroup } from './CanvasModels';
import { buildCookieHeader, normalizeCanvasCookie } from './CanvasSessionCookie';
import canvasAccountStore from './CanvasAccountStore';

/**
 * 100% 兼容 Android/iOS 版 TongJi_Canvas 的 JSON 导入/导出编解码器：
 * {
 *   "users": [{ "displayName": "张三(2150000)", "accessToken": "_canvas_middle_session=..." }],
 *   "courses": [{ "name": "高等数学", "members": ["张三(2150000)"] }]
 * }
 * 同时兼容旧版顶层数组格式 [{ "displayName"|"name", "accessToken"|"token" }]。
 */

export interface TransferUserEntry {
  displayName?: string;
  name?: string;
  accessToken?: string;
  token?: string;
}

export interface TransferCourseEntry {
  name?: string;
  members?: string[];
}

export interface TransferPayload {
  users: TransferUserEntry[];
  courses: TransferCourseEntry[];
}

export interface TransferImportSummary {
  importedUsers: number;
  skippedUsers: number;
  importedCourses: number;
  errorMessage: string;
}

export function serializeCanvasTransfer(accounts: CanvasAccount[], courses: CanvasCourseGroup[],
  cookieLookup: (accountId: string) => string): string {
  const nameById: Map<string, string> = new Map();
  const users: TransferUserEntry[] = [];
  for (let i = 0; i < accounts.length; i++) {
    const acc = accounts[i];
    nameById.set(acc.id, acc.displayName);
    const cookie = cookieLookup(acc.id);
    const entry: TransferUserEntry = {
      displayName: acc.displayName,
      accessToken: cookie !== '' ? buildCookieHeader(cookie) : ''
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

  const payload: TransferPayload = {
    users: users,
    courses: courseEntries
  };
  return JSON.stringify(payload, null, 2);
}

export function exportCurrentStoreToJson(): string {
  return serializeCanvasTransfer(
    canvasAccountStore.listAccounts(),
    canvasAccountStore.listCourses(),
    (accountId: string): string => canvasAccountStore.getCookie(accountId)
  );
}

export function parseTransferJson(rawJson: string): TransferPayload | null {
  const trimmed = rawJson.trim();
  if (trimmed === '') {
    return null;
  }
  try {
    const parsed: Object = JSON.parse(trimmed) as Object;
    if (Array.isArray(parsed)) {
      return { users: parsed as TransferUserEntry[], courses: [] };
    }
    const obj = parsed as TransferPayload;
    if (obj && Array.isArray(obj.users)) {
      return {
        users: obj.users,
        courses: Array.isArray(obj.courses) ? obj.courses : []
      };
    }
    return null;
  } catch (_e) {
    return null;
  }
}

export function importJsonIntoStore(rawJson: string): TransferImportSummary {
  const payload = parseTransferJson(rawJson);
  if (payload === null) {
    return {
      importedUsers: 0,
      skippedUsers: 0,
      importedCourses: 0,
      errorMessage: 'JSON 格式无效，请确认来自 TongJi_Canvas 或本应用导出的备份'
    };
  }

  let importedUsers = 0;
  let skippedUsers = 0;
  const idByName: Map<string, string> = new Map();

  for (let i = 0; i < payload.users.length; i++) {
    const u = payload.users[i];
    const name = (u.displayName ?? u.name ?? '').trim();
    const rawToken = (u.accessToken ?? u.token ?? '').trim();
    const normalized = normalizeCanvasCookie(rawToken);
    if (name === '' && normalized === '') {
      skippedUsers++;
      continue;
    }
    const sidMatch = /\(([0-9A-Za-z]{4,20})\)$/.exec(name);
    const sid = sidMatch !== null ? sidMatch[1] : '';
    const saved = canvasAccountStore.addOrUpdateAccount(name !== '' ? name : '导入账号', normalized, sid, false);
    idByName.set(saved.displayName, saved.id);
    if (name !== '') {
      idByName.set(name, saved.id);
    }
    importedUsers++;
  }

  // 把原有账号也纳入名称索引，便于课程组映射
  const allAccounts = canvasAccountStore.listAccounts();
  for (let i = 0; i < allAccounts.length; i++) {
    if (!idByName.has(allAccounts[i].displayName)) {
      idByName.set(allAccounts[i].displayName, allAccounts[i].id);
    }
  }

  let importedCourses = 0;
  for (let i = 0; i < payload.courses.length; i++) {
    const crs = payload.courses[i];
    const cName = (crs.name ?? '').trim();
    if (cName === '') {
      continue;
    }
    const memberNames = Array.isArray(crs.members) ? crs.members : [];
    const memberIds: string[] = [];
    for (let j = 0; j < memberNames.length; j++) {
      const matchedId = idByName.get(memberNames[j]);
      if (matchedId !== undefined && !memberIds.includes(matchedId)) {
        memberIds.push(matchedId);
      }
    }
    canvasAccountStore.createOrUpdateCourse(cName, memberIds);
    importedCourses++;
  }

  return {
    importedUsers: importedUsers,
    skippedUsers: skippedUsers,
    importedCourses: importedCourses,
    errorMessage: ''
  };
}
