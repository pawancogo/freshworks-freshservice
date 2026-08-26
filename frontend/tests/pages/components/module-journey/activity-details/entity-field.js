import { create, isVisible, text, collection } from 'ember-cli-page-object';
import { getter } from 'ember-cli-page-object/macros';

export default create({
  isEntityFieldVisible:  isVisible('.entity-field'),
  label: text('[data-test-id$="-label"]'),
  value: {
    scope: '[data-test-id$="-value"]',
    content: getter(function () {
      return document.querySelector(this.scope)?.innerHTML.trim();
    })
  },
  isAttachmentContainerVisible: isVisible('[data-test-id$="-value"] .attach-files'),
  attachmentFiles: collection('[data-test-id$="-value"] .file-info', {
    fileName: text('.file-name'),
    fileSize: text('.file-size')
  })
});