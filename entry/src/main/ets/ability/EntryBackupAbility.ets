import { BackupExtensionAbility, BundleVersion } from '@kit.CoreFileKit';

export default class EntryBackupAbility extends BackupExtensionAbility {
  async onBackup(): Promise<void> {
    // 系统云备份钩子，自动备份 filesDir/interknot_v2
  }

  async onRestore(_bundleVersion: BundleVersion): Promise<void> {
    // 系统云恢复钩子
  }
}
