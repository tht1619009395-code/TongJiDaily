import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { fileIo, picker } from '@kit.CoreFileKit';
import LocalStore, { BackupSnapshot } from '../storage/LocalStore';

export interface BackupResult {
  ok: boolean;
  cancelled: boolean;
  message: string;
}

/**
 * 基于 HarmonyOS 原生 DocumentViewPicker 的单文件 JSON 备份导出与导入恢复。
 * 零第三方压缩库依赖，秒级完成换机数据迁移。
 */
export async function exportLocalBackup(context: common.UIAbilityContext): Promise<BackupResult> {
  try {
    const docPicker = new picker.DocumentViewPicker(context);
    const opts = new picker.DocumentSaveOptions();
    opts.newFileNames = [`TJInterKnot_V2_Backup_${new Date().toISOString().slice(0, 10)}.json`];
    opts.fileSuffixChoices = ['.json'];
    const uris = await docPicker.save(opts);
    if (!uris || uris.length === 0) {
      return { ok: false, cancelled: true, message: '已取消导出' };
    }
    const snap = LocalStore.exportSnapshot();
    const f = fileIo.openSync(uris[0], fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
    fileIo.writeSync(f.fd, JSON.stringify(snap, null, 2));
    fileIo.closeSync(f);
    return { ok: true, cancelled: false, message: '数据备份已导出成功' };
  } catch (e) {
    return { ok: false, cancelled: false, message: `导出失败：${(e as Error).message || '未知错误'}` };
  }
}

export async function importLocalBackup(context: common.UIAbilityContext): Promise<BackupResult> {
  try {
    const docPicker = new picker.DocumentViewPicker(context);
    const opts = new picker.DocumentSelectOptions();
    opts.maxSelectNumber = 1;
    opts.fileSuffixFilters = ['.json'];
    const uris = await docPicker.select(opts);
    if (!uris || uris.length === 0) {
      return { ok: false, cancelled: true, message: '已取消导入' };
    }
    const f = fileIo.openSync(uris[0], fileIo.OpenMode.READ_ONLY);
    const stat = fileIo.statSync(f.fd);
    const buf = new ArrayBuffer(stat.size);
    fileIo.readSync(f.fd, buf);
    fileIo.closeSync(f);

    const bytes = new Uint8Array(buf);
    const decoder = util.TextDecoder.create('utf-8');
    const text = decoder.decodeToString(bytes);
    const snap = JSON.parse(text) as BackupSnapshot;
    const count = LocalStore.importSnapshot(snap);
    return { ok: true, cancelled: false, message: `已成功恢复 ${count} 个数据模块` };
  } catch (e) {
    return { ok: false, cancelled: false, message: `恢复失败：${(e as Error).message || '文件格式无效'}` };
  }
}
