import { create, isVisible, clickable, collection, text } from 'ember-cli-page-object';

const attachmentInfo = '.uploaded-files-info';
const uploadedInfo = '.attachment-count-wrapper';
const attachmentCount = uploadedInfo + ' .attachment-count';
const removeAll = '.remove-all';
const attachment = '[data-test-id="attached-file"]';
const fileName = '.file-name';
const fileDeleteBtn = '.delete-file';
const fileRetryBtn = '.retry-upload';

export default create({
  isAttachmentInfoVisible: isVisible(attachmentInfo),
  uploadedFilesText: text(uploadedInfo),
  attachmentsCount: text(attachmentCount),
  isRemoveAllBtnVisible: isVisible(removeAll),
  clickRemoveAll: clickable(removeAll),
  attachmentList: collection(attachment, {
    fileName: text(fileName),
    isFileDelBtnVisible: isVisible(fileDeleteBtn),
    clickFileDeleteBtn: clickable(fileDeleteBtn),
    isRetryBtnVisible: isVisible(fileRetryBtn),
    clickRetryBtn: clickable(fileRetryBtn)
  })
});
