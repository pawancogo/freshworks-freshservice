import { collection, create, hasClass, isVisible, text } from 'ember-cli-page-object';

const textFieldValue = '[data-test-id="cf_initiator_form_text"] .journey-data-field-value';
const emptyTextFieldValue = '[data-test-id="cf_initiator_form_empty_text"] .journey-data-field-value';
const emailFieldValue = '[data-test-id="cf_email"] .journey-data-field-value';
const paragraphField = '[data-test-id="cf_paragraph_field"]';
const multiSelectFieldValue = '[data-test-id="msf_multi_dropdown_field"] .journey-data-field-value';
const urlFieldValue = '[data-test-id="cf_url_field"] .journey-data-field-value';
const attachmentField = '[data-test-id="cf_attachment_field"]';
const attachedFiles = '[data-test-id="cf_attachment_field"] .list-file-item';
const attachedFileName = '.file-name';
const attachedFileDownloadBtn = '.attachment-download-link';
const emptyAttachmentFieldValue = '[data-test-id="cf_empty_attachment_field"] .journey-data-field-value';

export default create({
  isParagraphFieldVisible: isVisible(paragraphField),
  isParagraphTwoColumnField: hasClass('full-width-field', paragraphField),
  isAttachmentFieldVisible: isVisible(attachmentField),
  isAttachmentTwoColumnField: hasClass('full-width-field', attachmentField),
  emailFieldValue: text(emailFieldValue),
  textFieldValue: text(textFieldValue),
  emptyTextFieldValue: text(emptyTextFieldValue),
  multiSelectFieldValue: text(multiSelectFieldValue),
  urlFieldValue: text(urlFieldValue),
  attachedFiles: collection(attachedFiles, {
    fileName: text(attachedFileName),
    isDownloadBtnVisible: isVisible(attachedFileDownloadBtn)
  }),
  emptyAttachmentFieldValue: text(emptyAttachmentFieldValue)
});
