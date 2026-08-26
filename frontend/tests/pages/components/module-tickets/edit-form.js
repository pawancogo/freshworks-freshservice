import { triggerEvent } from '@ember/test-helpers';
import { clickable, fillable, create, isVisible, count, collection, hasClass } from 'ember-cli-page-object';

export default create({
	url: {
		showPage: (id) => `/tickets/${id}`
	},

	editExists: isVisible('[data-test-id="edit-tickets"]'),
	triggerEdit: clickable('[data-test-id="edit-tickets"]'),
	exists: isVisible('[data-test-field-name="edit-tickets-form"]'),
	update: clickable('[data-test-id="tickets-edit-form-submit"]'),
	cancel: clickable('[data-test-id="modal-cancel"]'),
	closeSideModal: clickable('[data-test-id="ember-modal-close"]'),

	// fields
	hasFieldSubject: isVisible('[data-test-field-name="subject"]'),
	hasFieldDescription: isVisible('[data-test-field-name="description"]'),
	hasFieldRequester: isVisible('[data-test-field-name="requesterId"]'),
	hasFieldRequestedFor: isVisible('[data-test-field-name="requestedFor"]'),
	hasFieldDepartment: isVisible('[data-test-field-name="departmentId"]'),
	hasFieldRequestedForId: isVisible('[data-test-field-name="requestedForId"]'),

	// errors
	hasErrorSubject: isVisible('[data-test-field-name="subject"] .form-field--errors'),
	hasErrorRequester: isVisible('[data-test-field-name="requesterId"] .form-field--errors'),
	hasErrorDescription: isVisible('[data-test-field-name="description"] .form-field--errors'),

	// inputs
	fillSubject: fillable('[data-test-field-name="subject"] input'),
	fillRequester: fillable('[data-test-field-name="requesterId"] input'),
	fillRequestedForId: fillable('[data-test-field-name="requestedForId"] input'),
	fillDescription: fillable('[data-test-field-name="description"] .froala-editor-container [contenteditable="true"]'),

	// code insert
	codeInsert: {
		clickInsertCode: clickable('[data-cmd="codeInsert"]'),
		viewCode: clickable('[data-cmd="html"]'),
		viewCodeActive: hasClass('fr-active', '[data-cmd="html"]'),
		insertedCodeCount: count('[rel="highlighter"]'),
		modalExists: isVisible('.froala-insert-code-modal'),
		submit: clickable('.froala-submit-code-insert'),
		fillCode: fillable('.froala-insert-code-modal textarea')
	},

	// attachments
	async addAttachment(fileName) {
		await triggerEvent('input#attach_file', 'change', { files: [new Blob([fileName])] });
	},
	removeAttachment: collection('[data-test-id="tickets-edit-form-container"] .attachment-list .list-file-item', {
		deleteFile: clickable('.delete-file')
	})
});
