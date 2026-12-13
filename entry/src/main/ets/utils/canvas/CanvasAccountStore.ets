import { asset } from '@kit.AssetStoreKit';
import { fileIo } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';
import { hostContext } from '../../constants/BasicConstants';
import accountInfoProvider from '../Encryption';
import {
  CanvasAccount,
  CanvasCourseGroup,
  CanvasStoreSnapshot
} from './CanvasModels';
import { normalizeCanvasCookie } from './CanvasSessionCookie';

export const CANVAS_STORE_UPDATED_EVENT: string = 'tongji_canvas_store_updated';

const ACCOUNTS_FILE_NAME: string = 'canvasAccounts.json';
const FALLBACK_COOKIES_FILE_NAME: string = 'canvasCookiesEnc.json';
const COOKIE_ALIAS_PREFIX: string = 'tongji_canvas_cookie_';
const ASSET_NOT_FOUND: number = 24000002;

function toBytes(text: string): Uint8Array {
  return new util.TextEncoder().encodeInto(text);
}

function fromBytes(bytes: Uint8Array): string {
  return util.TextDecoder.create('utf-8').decodeToString(bytes);
}

function generateId(prefix: string): string {
  const rand = Math.floor(Math.random() * 1000000).toString(36);
  return `${prefix}_${Date.now().toString(36)}_${rand}`;
}

/**
 * Canvas 账号与课程分组仓库：
 * - 元数据（账号显示名、学号、置顶、选中态、课程分组）保存在 filesDir/canvasAccounts.json；
 * - 敏感的 `_canvas_middle_session` Cookie 优先存入 HarmonyOS AssetStoreKit，不可用时降级到设备加密文件。
 */
class CanvasAccountStore {
  private loaded: boolean = false;
  private accounts: CanvasAccount[] = [];
  private courses: CanvasCourseGroup[] = [];
  private selectedIds: string[] = [];
  private fallbackCookieCache: Record<string, string> | null = null;

  private accountsFilePath(): string {
    return `${hostContext().filesDir}/${ACCOUNTS_FILE_NAME}`;
  }

  private fallbackFilePath(): string {
    return `${hostContext().filesDir}/${FALLBACK_COOKIES_FILE_NAME}`;
  }

  private ensureLoaded(): void {
    if (this.loaded) {
      return;
    }
    this.loaded = true;
    try {
      const path = this.accountsFilePath();
      if (!fileIo.accessSync(path)) {
        return;
      }
      const raw = fileIo.readTextSync(path);
      const parsed = JSON.parse(raw) as CanvasStoreSnapshot;
      if (parsed && Array.isArray(parsed.accounts)) {
        this.accounts = parsed.accounts;
      }
      if (parsed && Array.isArray(parsed.courses)) {
        this.courses = parsed.courses;
      }
      if (parsed && Array.isArray(parsed.selectedIds)) {
        this.selectedIds = parsed.selectedIds;
      }
    } catch (error) {
      console.warn(`CanvasAccountStore: load failed: ${JSON.stringify(error)}`);
    }
  }

  private persistMetadata(): void {
    try {
      const snapshot: CanvasStoreSnapshot = {
        accounts: this.accounts,
        courses: this.courses,
        selectedIds: this.selectedIds
      };
      const file = fileIo.openSync(
        this.accountsFilePath(),
        fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
      );
      try {
        fileIo.writeSync(file.fd, JSON.stringify(snapshot));
      } finally {
        fileIo.closeSync(file);
      }
    } catch (error) {
      console.error(`CanvasAccountStore: persistMetadata failed: ${JSON.stringify(error)}`);
    }
    try {
      hostContext().eventHub.emit(CANVAS_STORE_UPDATED_EVENT);
    } catch (_e) {
      // ignore if hostContext not ready
    }
  }

  private loadFallbackMap(): Record<string, string> {
    if (this.fallbackCookieCache !== null) {
      return this.fallbackCookieCache;
    }
    const result: Record<string, string> = {};
    try {
      const path = this.fallbackFilePath();
      if (fileIo.accessSync(path)) {
        const parsed = JSON.parse(fileIo.readTextSync(path)) as Record<string, string>;
        if (parsed && typeof parsed === 'object') {
          const keys = Object.keys(parsed);
          for (let i = 0; i < keys.length; i++) {
            result[keys[i]] = parsed[keys[i]];
          }
        }
      }
    } catch (_e) {
      // ignore
    }
    this.fallbackCookieCache = result;
    return result;
  }

  private persistFallbackMap(map: Record<string, string>): void {
    this.fallbackCookieCache = map;
    try {
      const file = fileIo.openSync(
        this.fallbackFilePath(),
        fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
      );
      try {
        fileIo.writeSync(file.fd, JSON.stringify(map));
      } finally {
        fileIo.closeSync(file);
      }
    } catch (error) {
      console.error(`CanvasAccountStore: persistFallbackMap failed: ${JSON.stringify(error)}`);
    }
  }

  private saveCookieSecret(accountId: string, normalizedCookie: string): void {
    if (normalizedCookie === '') {
      return;
    }
    const alias = `${COOKIE_ALIAS_PREFIX}${accountId}`;
    const attrs: asset.AssetMap = new Map();
    attrs.set(asset.Tag.SECRET, toBytes(normalizedCookie));
    attrs.set(asset.Tag.ALIAS, toBytes(alias));
    attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
    attrs.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
    try {
      asset.addSync(attrs);
      return;
    } catch (error) {
      const err = error as BusinessError;
      console.warn(`CanvasAccountStore: asset save failed (${err.code}), using encrypted file fallback`);
    }
    const map = this.loadFallbackMap();
    map[accountId] = accountInfoProvider.encryptText(normalizedCookie);
    this.persistFallbackMap(map);
  }

  getCookie(accountId: string): string {
    const alias = `${COOKIE_ALIAS_PREFIX}${accountId}`;
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, toBytes(alias));
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      const results = asset.querySync(query);
      if (results.length > 0) {
        const secret = results[0].get(asset.Tag.SECRET);
        if (secret instanceof Uint8Array) {
          return fromBytes(secret);
        }
      }
    } catch (error) {
      const err = error as BusinessError;
      if (err.code !== ASSET_NOT_FOUND) {
        console.warn(`CanvasAccountStore: asset load failed (${err.code})`);
      }
    }
    const map = this.loadFallbackMap();
    const cipher = map[accountId];
    if (cipher !== undefined && cipher !== '') {
      // 复用 Encryption 解密降级密文
      return this.decryptFallbackCipher(cipher);
    }
    return '';
  }

  private decryptFallbackCipher(cipher: string): string {
    if (!cipher.startsWith('v1:')) {
      return normalizeCanvasCookie(cipher);
    }
    return normalizeCanvasCookie(accountInfoProvider.decryptText(cipher));
  }

  private deleteCookieSecret(accountId: string): void {
    const alias = `${COOKIE_ALIAS_PREFIX}${accountId}`;
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, toBytes(alias));
    try {
      asset.removeSync(query);
    } catch (error) {
      const err = error as BusinessError;
      if (err.code !== ASSET_NOT_FOUND) {
        console.warn(`CanvasAccountStore: asset delete failed (${err.code})`);
      }
    }
    const map = this.loadFallbackMap();
    if (map[accountId] !== undefined) {
      const next: Record<string, string> = {};
      const keys = Object.keys(map);
      for (let i = 0; i < keys.length; i++) {
        if (keys[i] !== accountId) {
          next[keys[i]] = map[keys[i]];
        }
      }
      this.persistFallbackMap(next);
    }
  }

  listAccounts(): CanvasAccount[] {
    this.ensureLoaded();
    const pinnedList: CanvasAccount[] = [];
    const normalList: CanvasAccount[] = [];
    for (let i = 0; i < this.accounts.length; i++) {
      if (this.accounts[i].pinned) {
        pinnedList.push(this.accounts[i]);
      } else {
        normalList.push(this.accounts[i]);
      }
    }
    return pinnedList.concat(normalList);
  }

  listCourses(): CanvasCourseGroup[] {
    this.ensureLoaded();
    const pinnedList: CanvasCourseGroup[] = [];
    const normalList: CanvasCourseGroup[] = [];
    for (let i = 0; i < this.courses.length; i++) {
      if (this.courses[i].pinned) {
        pinnedList.push(this.courses[i]);
      } else {
        normalList.push(this.courses[i]);
      }
    }
    return pinnedList.concat(normalList);
  }

  getSelectedIds(): string[] {
    this.ensureLoaded();
    return this.selectedIds.slice();
  }

  getSelectedAccounts(): CanvasAccount[] {
    this.ensureLoaded();
    const result: CanvasAccount[] = [];
    for (let i = 0; i < this.accounts.length; i++) {
      if (this.selectedIds.includes(this.accounts[i].id)) {
        result.push(this.accounts[i]);
      }
    }
    return result;
  }

  findAccountById(id: string): CanvasAccount | undefined {
    this.ensureLoaded();
    for (let i = 0; i < this.accounts.length; i++) {
      if (this.accounts[i].id === id) {
        return this.accounts[i];
      }
    }
    return undefined;
  }

  /** 判断账号是否已存在（按学号 / Cookie / 名称匹配） */
  hasMatchingAccount(displayName: string, rawCookie: string, studentId: string = ''): boolean {
    this.ensureLoaded();
    const normalizedCookie = normalizeCanvasCookie(rawCookie);
    const trimmedName = displayName.trim();
    const trimmedSid = studentId.trim();
    for (let i = 0; i < this.accounts.length; i++) {
      const acc = this.accounts[i];
      if (trimmedSid !== '' && acc.studentId !== '' && acc.studentId === trimmedSid) {
        return true;
      }
      if (normalizedCookie !== '' && this.getCookie(acc.id) === normalizedCookie) {
        return true;
      }
      if (trimmedName !== '' && acc.displayName === trimmedName) {
        return true;
      }
    }
    return false;
  }

  /** 按名称合并课程分组成员（保留已有成员，用于 BatchTJ 备份导入不覆盖旧数据） */
  mergeCourseMembers(name: string, memberIds: string[]): CanvasCourseGroup {
    this.ensureLoaded();
    const trimmed = name.trim() !== '' ? name.trim() : '未命名课程组';
    const validIds = memberIds.filter((id: string): boolean => this.findAccountById(id) !== undefined);
    for (let i = 0; i < this.courses.length; i++) {
      if (this.courses[i].name === trimmed) {
        const merged = this.courses[i].memberIds.slice();
        for (let j = 0; j < validIds.length; j++) {
          if (!merged.includes(validIds[j])) {
            merged.push(validIds[j]);
          }
        }
        this.courses[i].memberIds = merged;
        this.persistMetadata();
        return this.courses[i];
      }
    }
    return this.createOrUpdateCourse(trimmed, validIds);
  }

  /** 新增或按学号 / Cookie / 名称去重更新账号，默认自动勾选 */
  addOrUpdateAccount(displayName: string, rawCookie: string, studentId: string = '', verified: boolean = false): CanvasAccount {
    this.ensureLoaded();
    const normalizedCookie = normalizeCanvasCookie(rawCookie);
    const trimmedName = displayName.trim() !== '' ? displayName.trim() : '未命名账号';
    const trimmedSid = studentId.trim();

    let existingIndex = -1;
    for (let i = 0; i < this.accounts.length; i++) {
      const acc = this.accounts[i];
      if (trimmedSid !== '' && acc.studentId !== '' && acc.studentId === trimmedSid) {
        existingIndex = i;
        break;
      }
      if (normalizedCookie !== '' && this.getCookie(acc.id) === normalizedCookie) {
        existingIndex = i;
        break;
      }
      if (acc.displayName === trimmedName) {
        existingIndex = i;
        break;
      }
    }

    const now = Date.now();
    if (existingIndex >= 0) {
      const target = this.accounts[existingIndex];
      target.displayName = trimmedName;
      if (trimmedSid !== '') {
        target.studentId = trimmedSid;
      }
      if (verified) {
        target.lastVerifiedAt = now;
      }
      if (normalizedCookie !== '') {
        this.saveCookieSecret(target.id, normalizedCookie);
      }
      if (!this.selectedIds.includes(target.id)) {
        this.selectedIds.push(target.id);
      }
      this.persistMetadata();
      return target;
    }

    const created: CanvasAccount = {
      id: generateId('acc'),
      displayName: trimmedName,
      studentId: trimmedSid,
      pinned: false,
      addedAt: now,
      lastVerifiedAt: verified ? now : 0
    };
    this.accounts.push(created);
    if (normalizedCookie !== '') {
      this.saveCookieSecret(created.id, normalizedCookie);
    }
    this.selectedIds.push(created.id);
    this.persistMetadata();
    return created;
  }

  renameAccount(accountId: string, newName: string): void {
    this.ensureLoaded();
    const trimmed = newName.trim();
    if (trimmed === '') {
      return;
    }
    for (let i = 0; i < this.accounts.length; i++) {
      if (this.accounts[i].id === accountId) {
        this.accounts[i].displayName = trimmed;
        this.persistMetadata();
        return;
      }
    }
  }

  updateAccountCookie(accountId: string, rawCookie: string, verified: boolean = false): boolean {
    this.ensureLoaded();
    const normalized = normalizeCanvasCookie(rawCookie);
    if (normalized === '') {
      return false;
    }
    for (let i = 0; i < this.accounts.length; i++) {
      if (this.accounts[i].id === accountId) {
        this.saveCookieSecret(accountId, normalized);
        if (verified) {
          this.accounts[i].lastVerifiedAt = Date.now();
        }
        this.persistMetadata();
        return true;
      }
    }
    return false;
  }

  deleteAccount(accountId: string): void {
    this.ensureLoaded();
    this.accounts = this.accounts.filter((a: CanvasAccount): boolean => a.id !== accountId);
    this.selectedIds = this.selectedIds.filter((id: string): boolean => id !== accountId);
    for (let i = 0; i < this.courses.length; i++) {
      this.courses[i].memberIds = this.courses[i].memberIds.filter((id: string): boolean => id !== accountId);
    }
    this.deleteCookieSecret(accountId);
    this.persistMetadata();
  }

  togglePinAccount(accountId: string): void {
    this.ensureLoaded();
    for (let i = 0; i < this.accounts.length; i++) {
      if (this.accounts[i].id === accountId) {
        this.accounts[i].pinned = !this.accounts[i].pinned;
        this.persistMetadata();
        return;
      }
    }
  }

  toggleSelectAccount(accountId: string): void {
    this.ensureLoaded();
    if (this.selectedIds.includes(accountId)) {
      this.selectedIds = this.selectedIds.filter((id: string): boolean => id !== accountId);
    } else {
      this.selectedIds.push(accountId);
    }
    this.persistMetadata();
  }

  selectAll(): void {
    this.ensureLoaded();
    this.selectedIds = this.accounts.map((a: CanvasAccount): string => a.id);
    this.persistMetadata();
  }

  deselectAll(): void {
    this.ensureLoaded();
    this.selectedIds = [];
    this.persistMetadata();
  }

  createOrUpdateCourse(name: string, memberIds: string[], courseId?: string): CanvasCourseGroup {
    this.ensureLoaded();
    const trimmed = name.trim() !== '' ? name.trim() : '未命名课程组';
    const validIds = memberIds.filter((id: string): boolean => this.findAccountById(id) !== undefined);
    if (courseId !== undefined && courseId !== '') {
      for (let i = 0; i < this.courses.length; i++) {
        if (this.courses[i].id === courseId) {
          this.courses[i].name = trimmed;
          this.courses[i].memberIds = validIds;
          this.persistMetadata();
          return this.courses[i];
        }
      }
    }
    for (let i = 0; i < this.courses.length; i++) {
      if (this.courses[i].name === trimmed) {
        this.courses[i].memberIds = validIds;
        this.persistMetadata();
        return this.courses[i];
      }
    }
    const created: CanvasCourseGroup = {
      id: generateId('crs'),
      name: trimmed,
      memberIds: validIds,
      pinned: false
    };
    this.courses.push(created);
    this.persistMetadata();
    return created;
  }

  deleteCourse(courseId: string): void {
    this.ensureLoaded();
    this.courses = this.courses.filter((c: CanvasCourseGroup): boolean => c.id !== courseId);
    this.persistMetadata();
  }

  togglePinCourse(courseId: string): void {
    this.ensureLoaded();
    for (let i = 0; i < this.courses.length; i++) {
      if (this.courses[i].id === courseId) {
        this.courses[i].pinned = !this.courses[i].pinned;
        this.persistMetadata();
        return;
      }
    }
  }

  isCourseFullySelected(course: CanvasCourseGroup): boolean {
    this.ensureLoaded();
    if (course.memberIds.length === 0) {
      return false;
    }
    for (let i = 0; i < course.memberIds.length; i++) {
      if (!this.selectedIds.includes(course.memberIds[i])) {
        return false;
      }
    }
    return true;
  }

  toggleSelectCourse(courseId: string): void {
    this.ensureLoaded();
    let target: CanvasCourseGroup | null = null;
    for (let i = 0; i < this.courses.length; i++) {
      if (this.courses[i].id === courseId) {
        target = this.courses[i];
        break;
      }
    }
    if (target === null || target.memberIds.length === 0) {
      return;
    }
    if (this.isCourseFullySelected(target)) {
      const toRemove = target.memberIds;
      this.selectedIds = this.selectedIds.filter((id: string): boolean => !toRemove.includes(id));
    } else {
      for (let i = 0; i < target.memberIds.length; i++) {
        const mid = target.memberIds[i];
        if (!this.selectedIds.includes(mid)) {
          this.selectedIds.push(mid);
        }
      }
    }
    this.persistMetadata();
  }
}

export default new CanvasAccountStore();
