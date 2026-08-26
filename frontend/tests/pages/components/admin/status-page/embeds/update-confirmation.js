import { create } from 'ember-cli-page-object';

export default create({
	scope: '.embed-update-confirmation-modal',
	header: {
		scope: '[data-test-id="update-embed-heading-id"]',
	},
	description: {
		scope: '[data-test-id="update-embed-description-id"]',
	},
	saveBtn: {
		scope: '[data-test-id="modal-submit"]',
	},
	cancelBtn: {
		scope: '[data-test-id="modal-cancel"]',
	},
});
