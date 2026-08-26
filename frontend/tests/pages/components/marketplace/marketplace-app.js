import { create, isVisible, text } from 'ember-cli-page-object';

export default create({

  showConfirmExists:isVisible('[data-test-id="marketplace-show-confirm"]'),
  uiModalBodyExists:isVisible('[data-test-id="ui-modal-body"]'),
  uiModalBodyText: text('[data-test-id="ui-modal-body"]'),
  cancelButtonExists: isVisible('[data-test-id="modal-cancel"]'),
  submitButtonExists: isVisible('[data-test-id="modal-submit"]'),
  modalCloseExists: isVisible('[data-test-id="ember-modal-close"]'),
  mkpAppListExists: isVisible('.marketplace-app-container'),
  showModalExists: isVisible('[data-test-id="marketplace-show-modal"]'),
});