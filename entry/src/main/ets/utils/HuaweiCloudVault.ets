import { authentication } from '@kit.AccountKit';
import { asset } from '@kit.AssetStoreKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { hostContext } from '../constants/BasicConstants';
import accountInfoProvider from './Encryption';
import UnifiedPreferences, { PASSWORD_KEY, UID_KEY } from './UnifyPreference';
import { aesCbcDecrypt, aesCbcEncrypt, decodeBase64, encodeBase64, encodeUtf8 } from './sync/CryptoAes';
import canvasAccountStore from './canvas/CanvasAccountStore';
import {
  exportCurrentStoreToJson,
  importJsonIntoStore
} from './canvas/CanvasAccountTransfer';

const HW_OPEN_ID_KEY: string = 'hw_account_open_id';
const HW_UNION_ID_KEY: string = 'hw_account_union_id';
const HW_SIGNED_IN_AT_KEY: string = 'hw_account_signed_in_at';
const HW_CLOUD_SYNC_ENABLED_KEY: string = 'hw_cloud_sync_enabled';
const HW_LAST_SYNC_AT_KEY: string = 'hw_cloud_last_sync_at';
const HW_LAST_SYNC_MODE_KEY: string = 'hw_cloud_last_sync_mode';

const VAULT_META_ALIAS: string = 'tongji_cloud_vault_meta_v1';
const VAULT_CHUNK_PREFIX: string = 'tongji_cloud_vault_chunk_v1_';
const VAULT_CHUNK_SIZE: number = 700;
const ASSET_NOT_FOUND: number = 24000002;
const FILE_VAULT_MAGIC: string = 'TJVAULT1';

export interface HuaweiAccountState {
  signedIn: boolean;
  openID: string;
  unionID: string;
  signedInAt: number;
  cloudSyncEnabled: boolean;
  lastSyncAt: number;
  lastSyncMode: string;
}

export interface HuaweiAuthOutcome {
  success: boolean;
  message: string;
  state: HuaweiAccountState;
}

export interface CloudSyncOutcome {
  success: boolean;
  message: string;
  mode: string;
  restoredUid: boolean;
  restoredCanvasCount: number;
}

interface CloudVaultPayload {
  version: number;
  updatedAt: number;
  tongjiUid: string;
  tongjiPassword: string;
  canvasBackupJson: string;
}

interface CloudVaultMeta {
  version: number;
  updatedAt: number;
  chunkCount: number;
  syncMode: string;
}

interface EncryptedVaultFile {
  magic: string;
  updatedAt: number;
  iv: string;
  cipher: string;
}

function toBytes(text: string): Uint8Array {
  return new util.TextEncoder().encodeInto(text);
}

function fromBytes(bytes: Uint8Array): string {
  return util.TextDecoder.create('utf-8').decodeToString(bytes);
}

function deriveAes128Key(passphrase: string): Uint8Array {
  const md = cryptoFramework.createMd('SHA256');
  md.updateSync({ data: encodeUtf8(`TongJiDaily_Vault::${passphrase}`) });
  const digest = md.digestSync().data;
  return digest.slice(0, 16);
}

export function maskHuaweiId(id: string): string {
  if (id.length <= 10) {
    return id;
  }
  return `${id.substring(0, 6)}...${id.substring(id.length - 4)}`;
}

/**
 * 华为账号登录与华为云端凭据保险箱：
 * 1. 通过 @kit.AccountKit 登录华为账号（获取 OpenID / UnionID）；
 * 2. 通过 @kit.AssetStoreKit (SYNC_TYPE = TRUSTED_ACCOUNT) 将同济账号密码与 Canvas 账号加密同步至华为云密钥链；
 * 3. 同时支持 AES-128-CBC 加密的 .tjvault 文件导出至华为云空间（系统文件选择器）与解密恢复。
 */
class HuaweiCloudVault {
  getState(): HuaweiAccountState {
    const openID = UnifiedPreferences.getSync(HW_OPEN_ID_KEY, '');
    return {
      signedIn: openID !== '',
      openID: openID,
      unionID: UnifiedPreferences.getSync(HW_UNION_ID_KEY, ''),
      signedInAt: UnifiedPreferences.getNumberSync(HW_SIGNED_IN_AT_KEY, 0),
      cloudSyncEnabled: UnifiedPreferences.getBoolSync(HW_CLOUD_SYNC_ENABLED_KEY, false),
      lastSyncAt: UnifiedPreferences.getNumberSync(HW_LAST_SYNC_AT_KEY, 0),
      lastSyncMode: UnifiedPreferences.getSync(HW_LAST_SYNC_MODE_KEY, '')
    };
  }

  setCloudSyncEnabled(enabled: boolean): void {
    UnifiedPreferences.putSync(HW_CLOUD_SYNC_ENABLED_KEY, enabled);
  }

  async signInWithHuaweiID(context: common.UIAbilityContext): Promise<HuaweiAuthOutcome> {
    try {
      const provider = new authentication.HuaweiIDProvider();
      const loginRequest = provider.createLoginWithHuaweiIDRequest();
      loginRequest.forceLogin = true;
      loginRequest.idTokenSignAlgorithm = authentication.IdTokenSignAlgorithm.PS256;
      loginRequest.state = util.generateRandomUUID();
      loginRequest.nonce = util.generateRandomUUID();

      const controller = new authentication.AuthenticationController(context);
      const response = await controller.executeRequest(loginRequest) as authentication.LoginWithHuaweiIDResponse;
      const credential = response.data;
      const resolvedOpenId = credential?.openID ?? '';
      const resolvedUnionId = credential?.unionID ?? '';
      if (credential === undefined || (resolvedOpenId === '' && resolvedUnionId === '')) {
        return {
          success: false,
          message: '未获取到华为账号凭据，请重试',
          state: this.getState()
        };
      }

      UnifiedPreferences.putSync(HW_OPEN_ID_KEY, resolvedOpenId !== '' ? resolvedOpenId : resolvedUnionId);
      UnifiedPreferences.putSync(HW_UNION_ID_KEY, resolvedUnionId);
      UnifiedPreferences.putSync(HW_SIGNED_IN_AT_KEY, Date.now());
      UnifiedPreferences.putSync(HW_CLOUD_SYNC_ENABLED_KEY, true);

      return {
        success: true,
        message: '华为账号登录成功，已开启云端凭据同步',
        state: this.getState()
      };
    } catch (error) {
      const err = error as BusinessError;
      const code = err.code ?? 0;
      let detail = `华为账号登录失败（错误码 ${code}）：${err.message ?? '未知错误'}`;
      if (code === 1001502003) {
        detail = '华为账号服务校验未通过（1001502003：Client ID 或签名 Profile 尚未在华为 AppGallery Connect 后台绑定）。如需使用原生账号授权，请在 AGC 为 com.tongji.daily 创建应用并配置正式 Client ID 与调试证书指纹；下方「华为云凭据同步」已直接复用系统已登录华为账号，可正常云同步与恢复。';
      } else if (code === 1001500001) {
        detail = '应用签名证书指纹与华为 AGC 后台不匹配（1001500001）。请在 AGC 后台添加当前调试证书 SHA-256 公钥指纹后重试；下方「华为云凭据同步」不受影响，可直接使用。';
      } else if (code === 1001502014) {
        detail = '当前应用尚未在 AGC 后台开通 Account Kit 授权范围（1001502014）。下方「华为云凭据同步」不受影响，可直接使用。';
      } else if (code === 1001502012) {
        detail = '已取消华为账号登录';
      } else if (code === 1001502001) {
        detail = '本机尚未在「系统设置 → 华为账号」登录华为账号，请先在系统设置中登录后重试';
      } else if (code === 1001502005) {
        detail = '网络连接异常（1001502005），请检查网络后重试';
      } else if (code === 1001500002) {
        detail = '正在处理上一次登录请求，请稍后再试';
      } else if (code === 1001502009) {
        detail = '华为账号服务暂时繁忙（1001502009），请稍后重试';
      }
      return {
        success: false,
        message: detail,
        state: this.getState()
      };
    }
  }

  async signOutHuaweiID(context: common.UIAbilityContext): Promise<HuaweiAuthOutcome> {
    try {
      const provider = new authentication.HuaweiIDProvider();
      const cancelRequest = provider.createCancelAuthorizationRequest();
      cancelRequest.state = `tj_out_${Date.now()}`;
      const controller = new authentication.AuthenticationController(context);
      await controller.executeRequest(cancelRequest);
    } catch (_e) {
      // 撤销授权失败不影响清理本地登录态
    }
    UnifiedPreferences.deleteSync(HW_OPEN_ID_KEY);
    UnifiedPreferences.deleteSync(HW_UNION_ID_KEY);
    UnifiedPreferences.deleteSync(HW_SIGNED_IN_AT_KEY);
    return {
      success: true,
      message: '已退出华为账号',
      state: this.getState()
    };
  }

  private buildVaultPayload(): CloudVaultPayload {
    return {
      version: 1,
      updatedAt: Date.now(),
      tongjiUid: accountInfoProvider.getUID(),
      tongjiPassword: accountInfoProvider.getPassword(),
      canvasBackupJson: exportCurrentStoreToJson()
    };
  }

  private writeAssetWithCloudSync(alias: string, secretText: string): string {
    const attempts: Array<[number, string]> = [
      [asset.SyncType.TRUSTED_ACCOUNT, '华为账号云同步 (TRUSTED_ACCOUNT)'],
      [asset.SyncType.TRUSTED_DEVICE, '可信设备同步 (TRUSTED_DEVICE)'],
      [asset.SyncType.NEVER, '本机安全资产库 (LOCAL)']
    ];

    for (let i = 0; i < attempts.length; i++) {
      const syncType = attempts[i][0];
      const modeName = attempts[i][1];
      const attrs: asset.AssetMap = new Map();
      attrs.set(asset.Tag.SECRET, toBytes(secretText));
      attrs.set(asset.Tag.ALIAS, toBytes(alias));
      attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      attrs.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
      if (syncType !== asset.SyncType.NEVER) {
        attrs.set(asset.Tag.SYNC_TYPE, syncType);
      }
      try {
        asset.addSync(attrs);
        return modeName;
      } catch (_error) {
        // 降级尝试下一个同步级别
      }
    }
    return '';
  }

  private readAssetText(alias: string): string {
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
        console.warn(`HuaweiCloudVault: readAssetText(${alias}) failed: ${err.code}`);
      }
    }
    return '';
  }

  private removeAsset(alias: string): void {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, toBytes(alias));
    try {
      asset.removeSync(query);
    } catch (_e) {
      // ignore
    }
  }

  hasCloudVaultRecord(): boolean {
    return this.readAssetText(VAULT_META_ALIAS) !== '';
  }

  /** 将同济账号密码 + Canvas 全部账号加密写入华为云资产库（按 700 字节分片避免超限） */
  syncToHuaweiCloud(): CloudSyncOutcome {
    const payload = this.buildVaultPayload();
    const serialized = JSON.stringify(payload);
    const bytes = encodeUtf8(serialized);
    const encoded = encodeBase64(bytes);

    const chunks: string[] = [];
    for (let offset = 0; offset < encoded.length; offset += VAULT_CHUNK_SIZE) {
      chunks.push(encoded.substring(offset, offset + VAULT_CHUNK_SIZE));
    }
    if (chunks.length === 0) {
      chunks.push('');
    }

    let usedMode = '';
    for (let i = 0; i < chunks.length; i++) {
      const mode = this.writeAssetWithCloudSync(`${VAULT_CHUNK_PREFIX}${i}`, chunks[i]);
      if (mode === '') {
        return {
          success: false,
          message: '写入华为安全资产库失败，请改用下方「华为云空间加密文件备份」',
          mode: '',
          restoredUid: false,
          restoredCanvasCount: 0
        };
      }
      if (usedMode === '') {
        usedMode = mode;
      }
    }

    const meta: CloudVaultMeta = {
      version: 1,
      updatedAt: payload.updatedAt,
      chunkCount: chunks.length,
      syncMode: usedMode
    };
    const metaMode = this.writeAssetWithCloudSync(VAULT_META_ALIAS, JSON.stringify(meta));
    if (metaMode === '') {
      return {
        success: false,
        message: '写入同步元数据失败',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0
      };
    }

    UnifiedPreferences.putSync(HW_LAST_SYNC_AT_KEY, payload.updatedAt);
    UnifiedPreferences.putSync(HW_LAST_SYNC_MODE_KEY, usedMode);

    const canvasCount = canvasAccountStore.listAccounts().length;
    const hasTongji = payload.tongjiUid !== '' && payload.tongjiPassword !== '';
    return {
      success: true,
      message: `同步成功（${usedMode}）：${hasTongji ? '同济账号密码 + ' : ''}${canvasCount} 个 Canvas 账号`,
      mode: usedMode,
      restoredUid: false,
      restoredCanvasCount: canvasCount
    };
  }

  /** 开启了自动同步时静默同步到华为云 */
  syncIfEnabled(): void {
    if (!UnifiedPreferences.getBoolSync(HW_CLOUD_SYNC_ENABLED_KEY, false)) {
      return;
    }
    try {
      this.syncToHuaweiCloud();
    } catch (_e) {
      // ignore background auto sync failures
    }
  }

  /** 从华为云资产库恢复同济账号密码与 Canvas 账号 */
  restoreFromHuaweiCloud(): CloudSyncOutcome {
    const metaRaw = this.readAssetText(VAULT_META_ALIAS);
    if (metaRaw === '') {
      return {
        success: false,
        message: '华为云资产库中未找到已同步的凭据，请先点击「立即同步到华为云」',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0
      };
    }

    let meta: CloudVaultMeta;
    try {
      meta = JSON.parse(metaRaw) as CloudVaultMeta;
    } catch (_e) {
      return {
        success: false,
        message: '云端凭据元数据损坏',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0
      };
    }

    let combined = '';
    for (let i = 0; i < meta.chunkCount; i++) {
      const piece = this.readAssetText(`${VAULT_CHUNK_PREFIX}${i}`);
      if (piece === '' && meta.chunkCount > 1) {
        return {
          success: false,
          message: `云端凭据分片 #${i} 尚未同步完成，请稍后重试`,
          mode: meta.syncMode,
          restoredUid: false,
          restoredCanvasCount: 0
        };
      }
      combined += piece;
    }

    try {
      const jsonText = fromBytes(decodeBase64(combined));
      const payload = JSON.parse(jsonText) as CloudVaultPayload;
      return this.applyRestoredPayload(payload, meta.syncMode);
    } catch (_e) {
      return {
        success: false,
        message: '解析云端凭据数据失败',
        mode: meta.syncMode,
        restoredUid: false,
        restoredCanvasCount: 0
      };
    }
  }

  clearHuaweiCloudVault(): void {
    const metaRaw = this.readAssetText(VAULT_META_ALIAS);
    let count = 16;
    if (metaRaw !== '') {
      try {
        const meta = JSON.parse(metaRaw) as CloudVaultMeta;
        if (meta.chunkCount > count) {
          count = meta.chunkCount;
        }
      } catch (_e) {
        // ignore
      }
    }
    for (let i = 0; i < count; i++) {
      this.removeAsset(`${VAULT_CHUNK_PREFIX}${i}`);
    }
    this.removeAsset(VAULT_META_ALIAS);
    UnifiedPreferences.deleteSync(HW_LAST_SYNC_AT_KEY);
    UnifiedPreferences.deleteSync(HW_LAST_SYNC_MODE_KEY);
  }

  /** 将同济账号密码与 Canvas 账号用用户口令 AES-128-CBC 加密保存为 .tjvault 文件（可在系统选择器直接存入华为云盘） */
  async exportEncryptedVaultToCloudDrive(context: common.UIAbilityContext, passphrase: string): Promise<CloudSyncOutcome> {
    if (passphrase.trim().length < 4) {
      return {
        success: false,
        message: '请设置至少 4 位备份加密口令',
        mode: '华为云空间加密文件',
        restoredUid: false,
        restoredCanvasCount: 0
      };
    }
    try {
      const payload = this.buildVaultPayload();
      const key = deriveAes128Key(passphrase.trim());
      const iv = cryptoFramework.createRandom().generateRandomSync(16).data;
      const cipher = aesCbcEncrypt(key, iv, JSON.stringify(payload));
      const envelope: EncryptedVaultFile = {
        magic: FILE_VAULT_MAGIC,
        updatedAt: payload.updatedAt,
        iv: encodeBase64(iv),
        cipher: cipher
      };

      const options = new picker.DocumentSaveOptions();
      options.newFileNames = [`TongJiDaily_CloudVault_${Date.now()}.tjvault`];
      options.defaultFilePathUri = 'file://docs/storage/Users/currentUser/';
      options.fileSuffixChoices = ['同济云端加密凭据|.tjvault'];
      const viewPicker = new picker.DocumentViewPicker(context);
      const uris: string[] = await viewPicker.save(options);
      if (uris.length === 0) {
        return { success: false, message: '已取消保存', mode: '', restoredUid: false, restoredCanvasCount: 0 };
      }
      const file = fileIo.openSync(uris[0], fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(file.fd, JSON.stringify(envelope));
      } finally {
        fileIo.closeSync(file);
      }
      return {
        success: true,
        message: '已加密保存凭据包（可在文件管理中同步至华为云空间）',
        mode: '华为云空间加密文件',
        restoredUid: false,
        restoredCanvasCount: canvasAccountStore.listAccounts().length
      };
    } catch (error) {
      const err = error as BusinessError;
      return {
        success: false,
        message: `加密备份失败：${err.message ?? err.code}`,
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0
      };
    }
  }

  /** 从华为云盘 / 本地 .tjvault 加密文件解密恢复同济账号密码与 Canvas 账号 */
  async importEncryptedVaultFromCloudDrive(context: common.UIAbilityContext, passphrase: string): Promise<CloudSyncOutcome> {
    if (passphrase.trim().length < 4) {
      return {
        success: false,
        message: '请输入备份时设置的加密口令（至少 4 位）',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0
      };
    }
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['同济云端加密凭据|.tjvault'];
      const viewPicker = new picker.DocumentViewPicker(context);
      const uris: string[] = await viewPicker.select(options);
      if (uris.length === 0) {
        return { success: false, message: '已取消选择文件', mode: '', restoredUid: false, restoredCanvasCount: 0 };
      }
      const file = fileIo.openSync(uris[0], fileIo.OpenMode.READ_ONLY);
      let rawText = '';
      try {
        const stat = fileIo.statSync(file.fd);
        const buf = new ArrayBuffer(stat.size);
        fileIo.readSync(file.fd, buf);
        rawText = fromBytes(new Uint8Array(buf));
      } finally {
        fileIo.closeSync(file);
      }

      const envelope = JSON.parse(rawText) as EncryptedVaultFile;
      if (!envelope || envelope.magic !== FILE_VAULT_MAGIC || !envelope.iv || !envelope.cipher) {
        return { success: false, message: '不是有效的 .tjvault 凭据备份文件', mode: '', restoredUid: false, restoredCanvasCount: 0 };
      }

      const key = deriveAes128Key(passphrase.trim());
      const iv = decodeBase64(envelope.iv);
      const plainJson = aesCbcDecrypt(key, iv, envelope.cipher);
      const payload = JSON.parse(plainJson) as CloudVaultPayload;
      return this.applyRestoredPayload(payload, '华为云空间加密文件');
    } catch (_error) {
      return {
        success: false,
        message: '解密失败，请检查加密口令是否正确',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0
      };
    }
  }

  private applyRestoredPayload(payload: CloudVaultPayload, mode: string): CloudSyncOutcome {
    let restoredUid = false;
    if (payload.tongjiUid !== undefined && payload.tongjiUid.trim() !== '') {
      UnifiedPreferences.putSync(UID_KEY, payload.tongjiUid.trim());
      restoredUid = true;
    }
    if (payload.tongjiPassword !== undefined && payload.tongjiPassword !== '') {
      UnifiedPreferences.putSync(PASSWORD_KEY, accountInfoProvider.encryptPassword(payload.tongjiPassword));
    }

    let restoredCanvasCount = 0;
    if (payload.canvasBackupJson !== undefined && payload.canvasBackupJson.trim() !== '') {
      const summary = importJsonIntoStore(payload.canvasBackupJson);
      restoredCanvasCount = summary.importedUsers;
    }

    return {
      success: true,
      message: `恢复成功：${restoredUid ? '同济账号密码 + ' : ''}${restoredCanvasCount} 个 Canvas 账号`,
      mode: mode,
      restoredUid: restoredUid,
      restoredCanvasCount: restoredCanvasCount
    };
  }
}

export default new HuaweiCloudVault();
