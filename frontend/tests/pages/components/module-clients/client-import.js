import { clickable, create, isPresent, text } from 'ember-cli-page-object';

const importModalDialog = '.import-modal-dialog';
const importModalTitle = '#modal-title';
const importModalSubmit = '[data-test-id="modal-submit"]';
const importModalCancel = '[data-test-id="modal-cancel"]';

export default create({
    title: text(importModalTitle),
        isModalPresent: isPresent(importModalDialog),
        clickNext: clickable(importModalSubmit),
        clickCancel: clickable(importModalCancel)
})