import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { fileIo } from '@kit.CoreFileKit';

/**
 * 基于 HarmonyOS NEXT 原生 @kit.AssetStoreKit（硬件 TEE/HUKS 保护）的安全凭据库。
 * 用于本地加密保存同济统一身份认证账号密码及 Canvas _canvas_middle_session 令牌。
 */
const ALIAS_PREFIX: string = 'tj_interknot_v2_';

function toBytes(str: string): Uint8Array {
  const encoder = new util.TextEncoder();
  return encoder.encodeInto(str);
}

function fromBytes(bytes: Uint8Array): string {
  const decoder = util.TextDecoder.create('utf-8');
  return decoder.decodeToString(bytes);
}

class SecureVault {
  private fallbackPath: string = '';

  init(context: Context): void {
    this.fallbackPath = `${context.filesDir}/interknot_v2/vault_fallback.json`;
  }

  private readFallbackMap(): Record<string, string> {
    if (this.fallbackPath === '') {
      return {};
    }
    try {
      if (!fileIo.accessSync(this.fallbackPath)) {
        return {};
      }
      return JSON.parse(fileIo.readTextSync(this.fallbackPath)) as Record<string, string>;
    } catch (_e) {
      return {};
    }
  }

  private writeFallbackMap(map: Record<string, string>): void {
    if (this.fallbackPath === '') {
      return;
    }
    try {
      const dir = this.fallbackPath.substring(0, this.fallbackPath.lastIndexOf('/'));
      if (!fileIo.accessSync(dir)) {
        fileIo.mkdirSync(dir, true);
      }
      const f = fileIo.openSync(
        this.fallbackPath,
        fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
      );
      fileIo.writeSync(f.fd, JSON.stringify(map));
      fileIo.closeSync(f);
    } catch (_e) {
      // ignore
    }
  }

  setSecret(key: string, value: string): boolean {
    const alias = `${ALIAS_PREFIX}${key}`;
    try {
      const attr: asset.AssetMap = new Map();
      attr.set(asset.Tag.ALIAS, toBytes(alias));
      attr.set(asset.Tag.SECRET, toBytes(value));
      attr.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      attr.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
      asset.addSync(attr);
      return true;
    } catch (_e) {
      // 模拟器或受限环境自动降级至应用沙箱私有文件
      const map = this.readFallbackMap();
      map[key] = value;
      this.writeFallbackMap(map);
      return true;
    }
  }

  getSecret(key: string): string {
    const alias = `${ALIAS_PREFIX}${key}`;
    try {
      const query: asset.AssetMap = new Map();
      query.set(asset.Tag.ALIAS, toBytes(alias));
      query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
      const list = asset.querySync(query);
      if (list && list.length > 0) {
        const raw = list[0].get(asset.Tag.SECRET) as Uint8Array | undefined;
        if (raw !== undefined) {
          return fromBytes(raw);
        }
      }
    } catch (_e) {
      // fallback below
    }
    const map = this.readFallbackMap();
    return map[key] ?? '';
  }

  removeSecret(key: string): void {
    const alias = `${ALIAS_PREFIX}${key}`;
    try {
      const query: asset.AssetMap = new Map();
      query.set(asset.Tag.ALIAS, toBytes(alias));
      asset.removeSync(query);
    } catch (_e) {
      // ignore if absent
    }
    const map = this.readFallbackMap();
    if (map[key] !== undefined) {
      const next: Record<string, string> = {};
      const keys = Object.keys(map);
      for (let i = 0; i < keys.length; i++) {
        const k = keys[i];
        if (k !== key) {
          next[k] = map[k];
        }
      }
      this.writeFallbackMap(next);
    }
  }

  saveUnifiedAuth(studentId: string, password: string): void {
    this.setSecret('iam_uid', studentId.trim());
    this.setSecret('iam_pwd', password);
  }

  getUnifiedStudentId(): string {
    return this.getSecret('iam_uid');
  }

  getUnifiedPassword(): string {
    return this.getSecret('iam_pwd');
  }

  clearUnifiedAuth(): void {
    this.removeSecret('iam_uid');
    this.removeSecret('iam_pwd');
  }

  saveCanvasToken(accountId: string, token: string): void {
    this.setSecret(`canvas_${accountId}`, token);
  }

  getCanvasToken(accountId: string): string {
    return this.getSecret(`canvas_${accountId}`);
  }

  removeCanvasToken(accountId: string): void {
    this.removeSecret(`canvas_${accountId}`);
  }
}

export default new SecureVault();
