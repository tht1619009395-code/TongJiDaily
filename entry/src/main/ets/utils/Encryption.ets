import { asset } from '@kit.AssetStoreKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';
import UnifiedPreference, { PASSWORD_KEY, UID_KEY } from './UnifyPreference';
import { aesCbcDecrypt, aesCbcEncrypt, decodeBase64, encodeBase64 } from './sync/CryptoAes';

const PWD_MASTER_KEY_ALIAS = 'tongji_daily_pwd_key_v1';
const PWD_FALLBACK_KEY_PREF = 'tongji_daily_pwd_key_fallback';
const ASSET_NOT_FOUND = 24000002;
const CIPHER_PREFIX = 'v1:';

function toUtf8Bytes(text: string): Uint8Array {
  return new util.TextEncoder().encodeInto(text);
}

function fromUtf8Bytes(bytes: Uint8Array): string {
  return util.TextDecoder.create('utf-8').decodeToString(bytes);
}

/**
 * 本地统一身份认证账号密码加密存储（同步接口，兼容 ArkWeb javaScriptProxy 与 PasswordDialog）。
 * 使用设备随机生成的 16 字节 AES-128 密钥（优先存入 HarmonyOS AssetStoreKit），
 * 每次加密生成独立 16 字节随机 IV，以 `v1:<ivBase64>:<cipherBase64>` 形式持久化。
 */
class AccountInfoProvider {
  private cachedKey: Uint8Array | null = null;

  private loadMasterKeyFromAsset(): Uint8Array | null {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, toUtf8Bytes(PWD_MASTER_KEY_ALIAS));
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      const results = asset.querySync(query);
      if (results.length > 0) {
        const secret = results[0].get(asset.Tag.SECRET);
        if (secret instanceof Uint8Array && secret.length === 16) {
          return secret;
        }
      }
    } catch (error) {
      const err = error as BusinessError;
      if (err.code !== ASSET_NOT_FOUND) {
        console.warn(`AccountInfoProvider: asset query failed: ${err.code}`);
      }
    }
    return null;
  }

  private saveMasterKeyToAsset(key: Uint8Array): boolean {
    const attrs: asset.AssetMap = new Map();
    attrs.set(asset.Tag.SECRET, key);
    attrs.set(asset.Tag.ALIAS, toUtf8Bytes(PWD_MASTER_KEY_ALIAS));
    attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
    attrs.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
    try {
      asset.addSync(attrs);
      return true;
    } catch (error) {
      const err = error as BusinessError;
      console.warn(`AccountInfoProvider: asset save failed: ${err.code}`);
      return false;
    }
  }

  private getOrCreateMasterKey(): Uint8Array {
    if (this.cachedKey !== null) {
      return this.cachedKey;
    }
    const fromAsset = this.loadMasterKeyFromAsset();
    if (fromAsset !== null) {
      this.cachedKey = fromAsset;
      return fromAsset;
    }
    const fallbackB64 = UnifiedPreference.getSync(PWD_FALLBACK_KEY_PREF, '');
    if (fallbackB64 !== '') {
      try {
        const decoded = decodeBase64(fallbackB64);
        if (decoded.length === 16) {
          this.cachedKey = decoded;
          return decoded;
        }
      } catch (_e) {
        // 损坏时重新生成
      }
    }
    const rand = cryptoFramework.createRandom();
    const key = rand.generateRandomSync(16).data;
    if (!this.saveMasterKeyToAsset(key)) {
      UnifiedPreference.putSync(PWD_FALLBACK_KEY_PREF, encodeBase64(key));
    }
    this.cachedKey = key;
    return key;
  }

  getUID(): string {
    return UnifiedPreference.getSync(UID_KEY, '');
  }

  encryptPassword(password: string): string {
    return this.encryptText(password);
  }

  encryptText(plainText: string): string {
    if (plainText === '') {
      return '';
    }
    try {
      const key = this.getOrCreateMasterKey();
      const iv = cryptoFramework.createRandom().generateRandomSync(16).data;
      const cipherText = aesCbcEncrypt(key, iv, plainText);
      return `${CIPHER_PREFIX}${encodeBase64(iv)}:${cipherText}`;
    } catch (error) {
      console.error(`AccountInfoProvider: encrypt failed: ${JSON.stringify(error)}`);
      return '';
    }
  }

  getPassword(): string {
    return this.decryptText(UnifiedPreference.getSync(PASSWORD_KEY, ''));
  }

  decryptText(raw: string): string {
    if (raw === '' || !raw.startsWith(CIPHER_PREFIX)) {
      return '';
    }
    const rest = raw.slice(CIPHER_PREFIX.length);
    const sep = rest.indexOf(':');
    if (sep <= 0) {
      return '';
    }
    const ivB64 = rest.slice(0, sep);
    const cipherB64 = rest.slice(sep + 1);
    try {
      const key = this.getOrCreateMasterKey();
      const iv = decodeBase64(ivB64);
      if (iv.length !== 16) {
        return '';
      }
      return aesCbcDecrypt(key, iv, cipherB64);
    } catch (error) {
      console.error(`AccountInfoProvider: decrypt failed: ${JSON.stringify(error)}`);
      return '';
    }
  }

  hasCredentials(): boolean {
    return this.getUID() !== '' && this.getPassword() !== '';
  }

  /** 将敏感字符串编码为 UTF-8（供外部辅助工具复用） */
  static encodeText(text: string): Uint8Array {
    return toUtf8Bytes(text);
  }

  static decodeText(bytes: Uint8Array): string {
    return fromUtf8Bytes(bytes);
  }
}

export default new AccountInfoProvider();
