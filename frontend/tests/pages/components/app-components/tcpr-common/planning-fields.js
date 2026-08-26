import { create, clickable, isVisible, count, text, fillable, value, triggerable } from 'ember-cli-page-object';

const SELECTORS = {
	CONFIRM_SUBMIT: '.ember-modal-dialog .ember-modal-footer [data-test-id="modal-submit"]',
	CONFIRM_CANCEL: '.ember-modal-dialog .ember-modal-footer [data-test-id="modal-cancel"]',
	ATTACHED_FILE: '[data-test-id="attached-file"]',
	ATTACHED_FILE_DELETE_BTN: '[data-test-id="attached-file"] [data-test-id="delete-btn"]',
	PLANNING_FIELD: {
		TITLE: '[data-test-id="planning-field-title"]',
		DESC: '[data-test-id="planning-field-description"]',
		EMPTY: '[data-test-id="empty-planning-field"]',
		EDITOR: '[data-test-id="planning-field-form"]'
	},
	PLANNING_EDITOR: {
		DESC_FIELD: '[data-test-field-name="description"] .froala-editor-container .fr-element',
		DESC_FIELD_ERROR: '[data-test-field-name="description"] .form-field--errors',
		ATTACH_FILE_INPUT: 'input[type=file]',
		CANCEL_BTN: '[data-test-id="planning-editor-cancel-btn"]',
		CANCEL_BTN_CONFIRM_POPUP: '[data-test-id="planning-editor-cancel-btn-confirm-popup"]',
		INSERT_LINK: '[data-cmd="insertLink"]',
		LINK_FIELD: '.fr-input-line input',
		SUBMIT_LINK: '.fr-action-buttons [data-cmd="linkInsert"]',
		SAVE_BTN: '[data-test-id="planning-editor-save-btn"]'
	},
	ACTION_BTN: {
		DELETE_FIELD: '[data-test-id="delete-planning-field-btn"]',
		EDIT_FIELD: '[data-test-id="edit-planning-field-btn"]',
	}
}

export default create({
	SELECTORS,
	planningField: {
		isEmpty: isVisible(SELECTORS.PLANNING_FIELD.EMPTY),
		titleText: text(SELECTORS.PLANNING_FIELD.TITLE),
		descText: text(SELECTORS.PLANNING_FIELD.DESC),
		planningFieldEditorOpen: isVisible(SELECTORS.PLANNING_FIELD.EDITOR),
		attachmentsCount: count(SELECTORS.ATTACHED_FILE),
		attachmentDeleteBtnExists: isVisible(SELECTORS.ATTACHED_FILE_DELETE_BTN),
		triggerDeleteAttachment: clickable(SELECTORS.ATTACHED_FILE_DELETE_BTN)
	},
	planningEditor: {
		cancelConfirmPopupExists: isVisible(SELECTORS.PLANNING_EDITOR.CANCEL_BTN_CONFIRM_POPUP),
		fillDescription: fillable(SELECTORS.PLANNING_EDITOR.DESC_FIELD),
		descriptionValue: value(SELECTORS.PLANNING_EDITOR.DESC_FIELD),
		descriptionValidationErrorExists: isVisible(SELECTORS.PLANNING_EDITOR.DESC_FIELD_ERROR),
		addAttachment: triggerable('change', SELECTORS.PLANNING_EDITOR.ATTACH_FILE_INPUT),
		clickInsertLink: clickable(SELECTORS.PLANNING_EDITOR.INSERT_LINK),
		fillLink: fillable(SELECTORS.PLANNING_EDITOR.LINK_FIELD),
		finishInsert: clickable(SELECTORS.PLANNING_EDITOR.SUBMIT_LINK),
		triggerSave: clickable(SELECTORS.PLANNING_EDITOR.SAVE_BTN),
		triggerCancel: clickable(SELECTORS.PLANNING_EDITOR.CANCEL_BTN)
	},
	actionButtons: {
		deleteActionExists: isVisible(SELECTORS.ACTION_BTN.DELETE_FIELD),
		triggerDeleteAction: clickable(SELECTORS.ACTION_BTN.DELETE_FIELD),
		editActionExists: isVisible(SELECTORS.ACTION_BTN.EDIT_FIELD),
		triggerEditAction: clickable(SELECTORS.ACTION_BTN.EDIT_FIELD),
	},
	confirmSubmit: clickable(SELECTORS.CONFIRM_SUBMIT),
	confirmCancel: clickable(SELECTORS.CONFIRM_CANCEL)
});
