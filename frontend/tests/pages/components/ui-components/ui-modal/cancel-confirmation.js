import { text } from 'ember-cli-page-object';
export default {
	scope: '[data-test-id="confirmation-side-modal-content"]',
	title: {
		scope: '[data-test-id="confirmation-side-modal-title"]'
	},
	message: text('[data-test-id="confirmation-side-modal-message"]'),
	cancelBtn: {
		scope: '[data-test-id="cancel-confirmation-cancel"]'
	},
	confirmBtn: {
		scope: '[data-test-id="cancel-confirmation-submit"]'
	}
};
