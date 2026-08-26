import { helper } from '@ember/component/helper';
import { getFileType } from 'freshservice/utils/file-preview-utils';

export function fileIcon([attachment]) {
  if (!attachment || !attachment.contentType || typeof attachment.contentType !== 'string') {
    return 'default-icon'; // Default fallback icon
  }

  const fileType = getFileType(attachment);

  return fileType ? `${fileType}-icon` : 'default-icon'; // Fallback to default icon
}

export default helper(fileIcon);
