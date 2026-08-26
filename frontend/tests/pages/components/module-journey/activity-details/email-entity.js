import { create, isVisible, text, collection } from 'ember-cli-page-object';
import { getter } from 'ember-cli-page-object/macros';

const emailHeading = '[data-test-id="email-heading"]';
const emailFromLabel = '[data-test-id="email-from-label"]';
const emailFromValue = '[data-test-id="email-from-value"]';
const emailToLabel = '[data-test-id="email-to-label"]';
const emailToValue = '[data-test-id="email-to-value"]';
const emailCCLabel = '[data-test-id="email-cc-label"]';
const emailCCValue = '[data-test-id="email-cc-value"]';
const emailSubjectLabel = '[data-test-id="email-subject-label"]';
const emailSubjectValue = '[data-test-id="email-subject-value"]';
const emailAttachmentsLabel = '[data-test-id="email-attachments-label"]';
const emailAttachmentsValue = '[data-test-id="email-attachments-value"]';
const emailBodyLabel = '[data-test-id="email-body-label"]';
const emailBodyValue = '[data-test-id="email-body-value"]';

export default create({
  emailHeading: text(emailHeading),
  isEmailFromLabelVisible: isVisible(emailFromLabel),
  emailFromValue: text(emailFromValue),
  isEmailToLabelVisible: isVisible(emailToLabel),
  emailToValue: text(emailToValue),
  isEmailCCLabelVisible: isVisible(emailCCLabel),
  emailCCValue: text(emailCCValue),
  isEmailSubjectLabelVisible: isVisible(emailSubjectLabel),
  emailSubjectValue: text(emailSubjectValue),
  isEmailAttachmentsLabelVisible: isVisible(emailAttachmentsLabel),
  emailAttachmentsLabel: text(emailAttachmentsLabel),
  isEmailAttachmentsValueVisible: isVisible(emailAttachmentsValue),
  attachmentFiles: collection(`${emailAttachmentsValue} .file-info`, {
    fileName: text('.file-name'),
    fileSize: text('.file-size')
  }),
  isEmailBodyLabelVisible: isVisible(emailBodyLabel),
  emailBodyValue: {
    scope: emailBodyValue,
    content: getter(function () {
      return document.querySelector(this.scope)?.innerHTML.trim();
    })
  },
});
