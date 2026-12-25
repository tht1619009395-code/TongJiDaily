import { fileIo, fileUri } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import LocalStore from '../storage/LocalStore';

export interface AvatarPresetOption {
  id: string;
  label: string;
  res: Resource;
}

export const AVATAR_PRESETS: AvatarPresetOption[] = [
  { id: '', label: '默认 · 雅', res: $r('app.media.startIcon') },
  { id: 'preset:furina', label: '芙宁娜', res: $r('app.media.mascot_furina') },
  { id: 'preset:ayaka', label: '神里绫华', res: $r('app.media.tab0_selected') },
  { id: 'preset:raiden', label: '雷电将军', res: $r('app.media.tab1_selected') },
  { id: 'preset:ellen', label: '艾莲', res: $r('app.media.tab2_selected') }
];

export function resolveAvatarSource(avatarUri: string): ResourceStr {
  const raw = (avatarUri || '').trim();
  if (raw === '') {
    return $r('app.media.startIcon');
  }
  for (let i = 0; i < AVATAR_PRESETS.length; i++) {
    if (AVATAR_PRESETS[i].id === raw) {
      return AVATAR_PRESETS[i].res;
    }
  }
  if (raw.startsWith('file://')) {
    return raw;
  }
  return $r('app.media.startIcon');
}

/**
 * 调用鸿蒙原生系统相册选择器挑选自定义头像，复制到应用私有沙箱并返回稳定 file:// URI（免敏感权限）。
 */
export async function pickCustomAvatarFromGallery(): Promise<string> {
  const dir = LocalStore.getStoreDir();
  if (dir === '') {
    return '';
  }
  try {
    const photoPicker = new photoAccessHelper.PhotoViewPicker();
    const opts = new photoAccessHelper.PhotoSelectOptions();
    opts.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    opts.maxSelectNumber = 1;
    const result = await photoPicker.select(opts);
    if (!result || !result.photoUris || result.photoUris.length === 0) {
      return '';
    }
    const srcUri = result.photoUris[0];

    // 清理历史自定义头像文件避免残留
    try {
      const files = fileIo.listFileSync(dir);
      for (let i = 0; i < files.length; i++) {
        if (files[i].startsWith('custom_avatar_')) {
          try {
            fileIo.unlinkSync(`${dir}/${files[i]}`);
          } catch (_eu) { /* ignore */ }
        }
      }
    } catch (_el) { /* ignore */ }

    const destPath = `${dir}/custom_avatar_${Date.now()}.jpg`;
    const srcFile = fileIo.openSync(srcUri, fileIo.OpenMode.READ_ONLY);
    const destFile = fileIo.openSync(
      destPath,
      fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
    );
    try {
      const chunk = new ArrayBuffer(65536);
      let readLen = fileIo.readSync(srcFile.fd, chunk);
      while (readLen > 0) {
        fileIo.writeSync(destFile.fd, chunk, { length: readLen });
        readLen = fileIo.readSync(srcFile.fd, chunk);
      }
    } finally {
      fileIo.closeSync(srcFile);
      fileIo.closeSync(destFile);
    }

    return fileUri.getUriFromPath(destPath);
  } catch (e) {
    console.error('AvatarManager: pickCustomAvatarFromGallery failed:', JSON.stringify(e));
    return '';
  }
}
