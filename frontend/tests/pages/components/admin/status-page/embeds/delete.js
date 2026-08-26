import { create } from 'ember-cli-page-object';

export default create({
	deleteModal: {
		scope: '.delete-status-embed',
		alertBanner: {
			scope: '[data-test-id="fs-alert-id"]',
		},
		heading: {
			scope: '[data-test-id="delete-embed-heading-id"]',
		},
		text: {
			scope: '[data-test-id="delete-embed-text-id"]',
		},
		deleteBtn: {
			scope: '[data-test-id="modal-submit"]',
		},
		cancelBtn: {
			scope: '[data-test-id="modal-cancel"]',
		},
	},
});
