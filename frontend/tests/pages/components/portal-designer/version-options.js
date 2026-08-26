import { create, collection, text, isVisible, hasClass, clickable, attribute, property } from 'ember-cli-page-object';

const SELECTORS = {
	CONFIRM_MIGRATION: '[data-test-field-name="confirm-migrate"] input',
	SUBMIT_BUTTON: '.portal-designer-modal .ember-modal-footer [data-test-id="modal-submit"]',
	CANCEL_BUTTON: '.portal-designer-modal .ember-modal-footer [data-test-id="modal-cancel"]',
	RESET_OPTIONS: '.portal-designer-modal .ember-modal-body [data-test-field-name="resetOption"]',
	SAVE_BUTTON: '#designer_save_button',
	PREVIEW_BUTTON: '#designer_preview_button',
	PUBLISH_BUTTON: '.publish-btn'
};

export default create({
	confirmProceedExist: isVisible('.confirm-proceed'),
	editedPagesTitleExist : isVisible('.edited-pages-desc'),
	editedPagesTitle: text('.edited-pages-desc'),
	modifiedPages: text('.pages li'),
	exists: isVisible('.version-options'),
	previewButtonExists: isVisible(SELECTORS.PREVIEW_BUTTON),
	previewButtonClick: clickable(SELECTORS.PREVIEW_BUTTON),
	publishButtonExists: isVisible(SELECTORS.PUBLISH_BUTTON),
	publishButtonDisabled: attribute('disabled', SELECTORS.PUBLISH_BUTTON),
	saveButtonExists: isVisible(SELECTORS.SAVE_BUTTON),
	saveButtonDisabled: attribute('disabled', SELECTORS.SAVE_BUTTON),
	resetModal: {
		title: text('.portal-designer-modal .ember-modal-header h4'),
		description: text('.portal-designer-modal .ember-modal-body p'),
		resetButtonDisabled: hasClass('disabled', SELECTORS.SUBMIT_BUTTON),
		exists: isVisible('.portal-designer-modal'),
		resetOptionsExists: isVisible(SELECTORS.RESET_OPTIONS),
		resetOptions: collection(SELECTORS.RESET_OPTIONS, {
			title: text('label h5'),
			desc: text('label .description p'),
			disabled: attribute('disabled', 'input')
		})
	},
	publishModal: {
		title: text('.portal-designer-modal .ember-modal-header h4'),
		publishButtonDisabled: hasClass('disabled', SELECTORS.SUBMIT_BUTTON),
		confirmMigrationChecked: property("checked", SELECTORS.CONFIRM_MIGRATION),
		confirmMigrationClick: clickable(SELECTORS.CONFIRM_MIGRATION),
		exists: isVisible('.portal-designer-modal publish-modal'),
		tryItOutConfirmExists: isVisible('.try-it-out-confirm')
	},
	saveModal: {
		scope: '.api-v1-deprecation-modal',
		title: text('[data-test-id="api-deprecation-modal-header"]'),
		body: isVisible('[data-test-id="api-deprecation-modal-content"]'),
		link: isVisible('[data-test-id="api-deprecation-modal-link"]'),
		closeClick: clickable('data-test-id="modal-submit"'),
	}
});