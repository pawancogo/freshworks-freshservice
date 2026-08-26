import {
	isVisible, create, count, fillable, clickable
	// clickOnText, value, collection, text, visitable
} from 'ember-cli-page-object';

export default create({
	exists: isVisible('.view-actions-dropdown'),
	deleteModalExists: isVisible('.view-action-delete-modal'),
	createModalExists: isVisible('.view-create-modal'),
	form: {
		// name text field
		nameFieldExists: isVisible('[data-test-field-name="name"] input'),
		fillNameField: fillable('[data-test-field-name="name"] input'),
		// visibility radio group field
		visibilityFieldCount: count('[data-test-field-name="visibility"]'),
		modifiedActionButtons: count('.view-modified-action-items button'),
		// group field
		groupFieldExists: isVisible('[data-test-field-name="groupId"]')
	},
	perform: {
		createView: {
			submit: clickable('.view-create-modal .form-button--submit'),
			cancel: clickable('.view-create-modal [data-test-id="modal-cancel"]')
		},
		deleteView: clickable('.view-action-delete-modal [data-test-id="modal-submit"]'),
		updateView: clickable('#view-action-save'),
		updateViewButtonExists: isVisible('#view-action-save'),
		saveAsNewView: clickable('#view-action-save-as'),
		discardChanges: clickable('#view-action-discard'),
	}
});
