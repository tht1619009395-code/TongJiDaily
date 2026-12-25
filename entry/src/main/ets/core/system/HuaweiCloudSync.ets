import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { asset } from '@kit.AssetStoreKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { exportBatchTjJson, parseBatchTjAccounts } from '../canvas/CanvasClient';
import { BackupSnapshot } from '../storage/LocalStore';
import LocalStore from '../storage/LocalStore';
import AppState from '../store/AppState';

const VAULT_META_ALIAS: string = 'interknot_hw_cloud_meta_v2';
const VAULT_CHUNK_PREFIX: string = 'interknot_hw_cloud_chunk_v2_';
const VAULT_CHUNK_SIZE: number = 700;
const VAULT_FILE_MAGIC: string = 'TJVAULT2';

export interface CloudSyncResult {
  ok: boolean;
  message: string;
  mode: string;
  restoredUid: boolean;
  restoredCanvasCount: number;
  restoredDataSections: number;
}

interface CloudVaultPayload {
  version: number;
  updatedAt: number;
  tongjiUid: string;
  tongjiPassword: string;
  canvasBackupJson: string;
}

interface CloudFilePayload {
  version: number;
  updatedAt: number;
  tongjiUid: string;
  tongjiPassword: string;
  canvasBackupJson: string;
  snapshot?: BackupSnapshot;
}

interface CloudVaultMeta {
  version: number;
  updatedAt: number;
  chunkCount: number;
  syncMode: string;
}

interface EncryptedVaultEnvelope {
  magic: string;
  updatedAt: number;
  iv: string;
  cipher: string;
}

function toUtf8(text: string): Uint8Array {
  return new util.TextEncoder().encodeInto(text);
}

function fromUtf8(bytes: Uint8Array): string {
  return util.TextDecoder.create('utf-8').decodeToString(bytes);
}

function encodeBase64(bytes: Uint8Array): string {
  return new util.Base64Helper().encodeToStringSync(bytes);
}

function decodeBase64(text: string): Uint8Array {
  return new util.Base64Helper().decodeSync(text);
}

function deriveAes128Key(passphrase: string): Uint8Array {
  const md = cryptoFramework.createMd('SHA256');
  md.updateSync({ data: toUtf8(`TJInterKnot_HwCloudVault::${passphrase}`) });
  return md.digestSync().data.slice(0, 16);
}

async function aesCbcEncrypt(plainBytes: Uint8Array, keyBytes: Uint8Array): Promise<[Uint8Array, Uint8Array]> {
  const rand = cryptoFramework.createRandom();
  const ivBlob = await rand.generateRandom(16);
  const symKeyGen = cryptoFramework.createSymKeyGenerator('AES128');
  const symKey = await symKeyGen.convertKey({ data: keyBytes });
  const cipher = cryptoFramework.createCipher('AES128|CBC|PKCS7');
  const ivParams: cryptoFramework.IvParamsSpec = {
    algName: 'IvParamsSpec',
    iv: ivBlob
  };
  await cipher.init(cryptoFramework.CryptoMode.ENCRYPT_MODE, symKey, ivParams);
  const encrypted = await cipher.doFinal({ data: plainBytes });
  return [ivBlob.data, encrypted.data];
}

async function aesCbcDecrypt(cipherBytes: Uint8Array, keyBytes: Uint8Array, ivBytes: Uint8Array): Promise<Uint8Array> {
  const symKeyGen = cryptoFramework.createSymKeyGenerator('AES128');
  const symKey = await symKeyGen.convertKey({ data: keyBytes });
  const decipher = cryptoFramework.createCipher('AES128|CBC|PKCS7');
  const ivParams: cryptoFramework.IvParamsSpec = {
    algName: 'IvParamsSpec',
    iv: { data: ivBytes }
  };
  await decipher.init(cryptoFramework.CryptoMode.DECRYPT_MODE, symKey, ivParams);
  const decrypted = await decipher.doFinal({ data: cipherBytes });
  return decrypted.data;
}

/**
 * 华为账号云端同步与云空间加密保险箱（100% 自研 HarmonyOS API 26 原生实现）：
 * 1. 直接复用本机系统已登录华为账号，通过 @kit.AssetStoreKit (SYNC_TYPE = TRUSTED_ACCOUNT) 同步同济认证与 Canvas 凭据；
 * 2. 支持 AES-128-CBC 加密的 .tjvault 文件保存至华为云盘并随时一键解密恢复全部凭据与课表/考试/待办/绩点。
 */
class HuaweiCloudSync {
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
      attrs.set(asset.Tag.SECRET, toUtf8(secretText));
      attrs.set(asset.Tag.ALIAS, toUtf8(alias));
      attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      attrs.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
      if (syncType !== asset.SyncType.NEVER) {
        attrs.set(asset.Tag.SYNC_TYPE, syncType);
      }
      try {
        asset.addSync(attrs);
        return modeName;
      } catch (_e) {
        // 降级尝试下一个同步级别
      }
    }
    return '';
  }

  private readAssetText(alias: string): string {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, toUtf8(alias));
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      const results = asset.querySync(query);
      if (results.length > 0) {
        const secret = results[0].get(asset.Tag.SECRET);
        if (secret instanceof Uint8Array) {
          return fromUtf8(secret);
        }
      }
    } catch (_e) { /* ignore */ }
    return '';
  }

  private removeAsset(alias: string): void {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, toUtf8(alias));
    try {
      asset.removeSync(query);
    } catch (_e) { /* ignore */ }
  }

  uploadToHuaweiCloud(): CloudSyncResult {
    const fullCanvas = AppState.getFullCanvasAccounts(false);
    const uid = AppState.studentId;
    const pwd = AppState.loadUnifiedPassword();
    if (uid === '' && pwd === '' && fullCanvas.length === 0) {
      return {
        ok: false,
        message: '当前尚未配置同济账号或 Canvas 签到账号，无需上传',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0,
        restoredDataSections: 0
      };
    }

    const payload: CloudVaultPayload = {
      version: 2,
      updatedAt: Date.now(),
      tongjiUid: uid,
      tongjiPassword: pwd,
      canvasBackupJson: exportBatchTjJson(fullCanvas)
    };
    const encoded = encodeBase64(toUtf8(JSON.stringify(payload)));
    const chunkCount = Math.max(1, Math.ceil(encoded.length / VAULT_CHUNK_SIZE));

    // 清理可能遗留的旧分片
    const prevMetaRaw = this.readAssetText(VAULT_META_ALIAS);
    let prevChunks = 0;
    if (prevMetaRaw !== '') {
      try {
        const pm = JSON.parse(prevMetaRaw) as CloudVaultMeta;
        prevChunks = pm.chunkCount || 0;
      } catch (_e) { /* ignore */ }
    }

    let syncMode = '';
    for (let i = 0; i < chunkCount; i++) {
      const slice = encoded.slice(i * VAULT_CHUNK_SIZE, (i + 1) * VAULT_CHUNK_SIZE);
      const mode = this.writeAssetWithCloudSync(`${VAULT_CHUNK_PREFIX}${i}`, slice);
      if (mode === '') {
        return {
          ok: false,
          message: '写入华为云密钥链失败，请确认设备已登录华为账号并解锁屏幕',
          mode: '',
          restoredUid: false,
          restoredCanvasCount: 0,
          restoredDataSections: 0
        };
      }
      if (syncMode === '') {
        syncMode = mode;
      }
    }

    for (let i = chunkCount; i < prevChunks; i++) {
      this.removeAsset(`${VAULT_CHUNK_PREFIX}${i}`);
    }

    const meta: CloudVaultMeta = {
      version: 2,
      updatedAt: payload.updatedAt,
      chunkCount: chunkCount,
      syncMode: syncMode
    };
    this.writeAssetWithCloudSync(VAULT_META_ALIAS, JSON.stringify(meta));

    AppState.updateSettings({
      cloudLastSyncAt: payload.updatedAt,
      cloudLastSyncMode: syncMode
    });

    return {
      ok: true,
      message: `已加密上传（${syncMode}，含 ${fullCanvas.length} 个 Canvas 账号）`,
      mode: syncMode,
      restoredUid: false,
      restoredCanvasCount: fullCanvas.length,
      restoredDataSections: 0
    };
  }

  restoreFromHuaweiCloud(): CloudSyncResult {
    const metaRaw = this.readAssetText(VAULT_META_ALIAS);
    if (metaRaw === '') {
      return {
        ok: false,
        message: '华为云密钥链中未找到已同步的凭据记录',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0,
        restoredDataSections: 0
      };
    }

    try {
      const meta = JSON.parse(metaRaw) as CloudVaultMeta;
      const chunks: string[] = [];
      for (let i = 0; i < (meta.chunkCount || 0); i++) {
        const part = this.readAssetText(`${VAULT_CHUNK_PREFIX}${i}`);
        if (part === '') {
          return {
            ok: false,
            message: '云端凭据分片不完整，请等待华为云同步完成后重试',
            mode: meta.syncMode || '',
            restoredUid: false,
            restoredCanvasCount: 0,
            restoredDataSections: 0
          };
        }
        chunks.push(part);
      }

      const rawJson = fromUtf8(decodeBase64(chunks.join('')));
      const payload = JSON.parse(rawJson) as CloudVaultPayload;

      let restoredUid = false;
      if (payload.tongjiUid && payload.tongjiPassword) {
        AppState.saveUnifiedAuth(payload.tongjiUid, payload.tongjiPassword);
        restoredUid = true;
      }
      let canvasAdded = 0;
      if (payload.canvasBackupJson) {
        const parsed = parseBatchTjAccounts(payload.canvasBackupJson);
        if (parsed.length > 0) {
          canvasAdded = AppState.importCanvasAccounts(parsed);
        }
      }

      AppState.updateSettings({
        cloudLastSyncAt: Date.now(),
        cloudLastSyncMode: meta.syncMode || '华为账号云同步'
      });

      return {
        ok: true,
        message: `恢复成功：${restoredUid ? '已恢复同济统一认证，' : ''}导入 ${canvasAdded} 个新 Canvas 账号`,
        mode: meta.syncMode || '',
        restoredUid: restoredUid,
        restoredCanvasCount: canvasAdded,
        restoredDataSections: 0
      };
    } catch (_e) {
      return {
        ok: false,
        message: '解析华为云端凭据失败，数据可能已损坏',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0,
        restoredDataSections: 0
      };
    }
  }

  clearHuaweiCloudVault(): void {
    const metaRaw = this.readAssetText(VAULT_META_ALIAS);
    let count = 0;
    if (metaRaw !== '') {
      try {
        const meta = JSON.parse(metaRaw) as CloudVaultMeta;
        count = meta.chunkCount || 0;
      } catch (_e) { /* ignore */ }
    }
    for (let i = 0; i < count; i++) {
      this.removeAsset(`${VAULT_CHUNK_PREFIX}${i}`);
    }
    this.removeAsset(VAULT_META_ALIAS);
    AppState.updateSettings({ cloudLastSyncAt: 0, cloudLastSyncMode: '' });
  }

  async exportEncryptedVaultToCloudDrive(context: common.UIAbilityContext, passphrase: string): Promise<CloudSyncResult> {
    if (passphrase.trim().length < 4) {
      return {
        ok: false,
        message: '请输入至少 4 位加密口令',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0,
        restoredDataSections: 0
      };
    }
    try {
      const fullCanvas = AppState.getFullCanvasAccounts(false);
      const payload: CloudFilePayload = {
        version: 2,
        updatedAt: Date.now(),
        tongjiUid: AppState.studentId,
        tongjiPassword: AppState.loadUnifiedPassword(),
        canvasBackupJson: exportBatchTjJson(fullCanvas),
        snapshot: LocalStore.exportSnapshot()
      };
      const key = deriveAes128Key(passphrase.trim());
      const enc = await aesCbcEncrypt(toUtf8(JSON.stringify(payload)), key);
      const env: EncryptedVaultEnvelope = {
        magic: VAULT_FILE_MAGIC,
        updatedAt: payload.updatedAt,
        iv: encodeBase64(enc[0]),
        cipher: encodeBase64(enc[1])
      };

      const d = new Date();
      const stamp = `${d.getFullYear()}${String(d.getMonth() + 1).padStart(2, '0')}${String(d.getDate()).padStart(2, '0')}`;
      const docPicker = new picker.DocumentViewPicker(context);
      const opts = new picker.DocumentSaveOptions();
      opts.newFileNames = [`TJInterKnot_CloudVault_${stamp}.tjvault`];
      opts.fileSuffixChoices = ['.tjvault'];
      const uris = await docPicker.save(opts);
      if (!uris || uris.length === 0) {
        return {
          ok: false,
          message: '已取消保存到云盘',
          mode: '',
          restoredUid: false,
          restoredCanvasCount: 0,
          restoredDataSections: 0
        };
      }
      const f = fileIo.openSync(uris[0], fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      fileIo.writeSync(f.fd, JSON.stringify(env));
      fileIo.closeSync(f);

      AppState.updateSettings({
        cloudLastSyncAt: payload.updatedAt,
        cloudLastSyncMode: '华为云盘加密文件 (.tjvault)'
      });
      return {
        ok: true,
        message: `已 AES 加密导出至云盘（含课表、考试、待办、绩点与 ${fullCanvas.length} 个 Canvas 账号）`,
        mode: '华为云盘 (.tjvault)',
        restoredUid: false,
        restoredCanvasCount: fullCanvas.length,
        restoredDataSections: 5
      };
    } catch (_e) {
      return {
        ok: false,
        message: '导出加密备份失败，请稍后重试',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0,
        restoredDataSections: 0
      };
    }
  }

  async importEncryptedVaultFromCloudDrive(context: common.UIAbilityContext, passphrase: string): Promise<CloudSyncResult> {
    if (passphrase.trim().length < 4) {
      return {
        ok: false,
        message: '请输入保存时设置的解密口令（至少 4 位）',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0,
        restoredDataSections: 0
      };
    }
    try {
      const docPicker = new picker.DocumentViewPicker(context);
      const opts = new picker.DocumentSelectOptions();
      opts.maxSelectNumber = 1;
      const uris = await docPicker.select(opts);
      if (!uris || uris.length === 0) {
        return {
          ok: false,
          message: '已取消选择备份文件',
          mode: '',
          restoredUid: false,
          restoredCanvasCount: 0,
          restoredDataSections: 0
        };
      }

      const f = fileIo.openSync(uris[0], fileIo.OpenMode.READ_ONLY);
      const st = fileIo.statSync(f.fd);
      const buf = new ArrayBuffer(Math.max(1, st.size));
      const readLen = fileIo.readSync(f.fd, buf);
      fileIo.closeSync(f);
      const rawText = fromUtf8(new Uint8Array(buf, 0, readLen));

      const env = JSON.parse(rawText) as EncryptedVaultEnvelope;
      if (env.magic !== VAULT_FILE_MAGIC && env.magic !== 'TJVAULT1') {
        return {
          ok: false,
          message: '所选文件不是有效的 .tjvault 加密备份文件',
          mode: '',
          restoredUid: false,
          restoredCanvasCount: 0,
          restoredDataSections: 0
        };
      }

      // 兼容 V2 与 V1 密钥派生
      let plainText = '';
      try {
        const keyV2 = deriveAes128Key(passphrase.trim());
        const dec = await aesCbcDecrypt(decodeBase64(env.cipher), keyV2, decodeBase64(env.iv));
        plainText = fromUtf8(dec);
      } catch (_e1) {
        const md1 = cryptoFramework.createMd('SHA256');
        md1.updateSync({ data: toUtf8(`TongJiDaily_Vault::${passphrase.trim()}`) });
        const keyV1 = md1.digestSync().data.slice(0, 16);
        const dec1 = await aesCbcDecrypt(decodeBase64(env.cipher), keyV1, decodeBase64(env.iv));
        plainText = fromUtf8(dec1);
      }

      const payload = JSON.parse(plainText) as CloudFilePayload;
      let restoredUid = false;
      if (payload.tongjiUid && payload.tongjiPassword) {
        AppState.saveUnifiedAuth(payload.tongjiUid, payload.tongjiPassword);
        restoredUid = true;
      }
      let canvasAdded = 0;
      if (payload.canvasBackupJson) {
        const parsed = parseBatchTjAccounts(payload.canvasBackupJson);
        if (parsed.length > 0) {
          canvasAdded = AppState.importCanvasAccounts(parsed);
        }
      }
      let sections = 0;
      if (payload.snapshot) {
        sections = LocalStore.importSnapshot(payload.snapshot);
        AppState.reloadAll();
      }
      AppState.updateSettings({
        cloudLastSyncAt: Date.now(),
        cloudLastSyncMode: '华为云盘加密恢复 (.tjvault)'
      });
      return {
        ok: true,
        message: `解密恢复成功：${restoredUid ? '已恢复统一认证、' : ''}${canvasAdded} 个 Canvas 账号${sections > 0 ? `、${sections} 项学习数据` : ''}`,
        mode: '华为云盘 (.tjvault)',
        restoredUid: restoredUid,
        restoredCanvasCount: canvasAdded,
        restoredDataSections: sections
      };
    } catch (_e) {
      return {
        ok: false,
        message: '解密失败：口令不正确或文件已损坏',
        mode: '',
        restoredUid: false,
        restoredCanvasCount: 0,
        restoredDataSections: 0
      };
    }
  }
}

export default new HuaweiCloudSync();
