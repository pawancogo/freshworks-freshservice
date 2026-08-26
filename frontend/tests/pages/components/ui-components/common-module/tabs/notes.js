import { create, isVisible, fillable, clickable, collection, text, property } from 'ember-cli-page-object';
import { find } from '@ember/test-helpers';

export default create({
	modalExists: isVisible('.note-form-modal'),
	deleteModalExists: isVisible('.note-delete-confirm-modal'),
	fillDescription: fillable('.froala-editor-container .fr-element'),
	createNote: clickable('[data-test-id="note-form-submit"]'),
	cancelAction: clickable('[data-test-id="modal-cancel"]'),

	isFormNotifyEmailVisible: isVisible('[data-test-field-name="notifyEmails"]'),
	addNewBtn: clickable('[data-test-id="add-note-btn"]'),
	formNotifyEmails: collection('.ember-power-select-multiple-options', {
		email: text('.ember-power-select-multiple-option'),
	}),
	entities: collection('[data-test-id=entity-card]', {
		description: text('.entity-card--desc-text'),
		anchorTargetLink: collection('a', {
			target: property('target')
		}),
		privateNoteExists: isVisible('.entity-card--private-icon'),
		editNoteBtn: clickable('[data-test-id="edit-note-btn"]'),
		deleteNoteBtn: clickable('[data-test-id="delete-note-btn"]'),
		attachments: collection('button.delete-file', {
			openDeleteModal: clickable(this)
		})
	}),
	deleteAttachmentModalExists: isVisible('.delete-attachment-confirm-modal'),
	deleteAttachment: clickable('.btn-danger'),
	confirmDelete: clickable('[data-test-id="modal-submit"]'),
	scrollInfinityLoaderInView: () => find('.load-spinner').scrollIntoView(),
	isNoteTypeDropdownVisible: isVisible('[data-test-field-name=change-note-type]'),
});
