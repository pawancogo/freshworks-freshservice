import { property } from 'ember-cli-page-object';

export default {
	scope: '#status-page-customization-footer',
	saveButton: {
		scope: '.form-button--submit',
		isDisabled: property('disabled'),
	},
	cancelButton: {
		scope: '.form-button--reset',
	},
};

export const cancelPopup = {
	scope: '.cancel-confirmation-modal',
	title: {
		scope: '.title',
	},
	footer: {
		scope: '.ember-modal-footer',
		submit: {
			scope: '[data-test-id="modal-submit"]',
		},
		cancel: {
			scope: '[data-test-id="modal-cancel"]',
		},
	},
};
