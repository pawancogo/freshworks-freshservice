export default {
	scope: '.cancel-confirmation-modal',
	title: {
		scope: '.title',
	},
	description: {
		scope: '.ember-modal-body'
	},
	footer: {
		scope: '.ember-modal-footer',
		discard: {
			scope: '[data-test-id="modal-submit"]',
		},
		cancel: {
			scope: '[data-test-id="modal-cancel"]',
		},
	},
};
