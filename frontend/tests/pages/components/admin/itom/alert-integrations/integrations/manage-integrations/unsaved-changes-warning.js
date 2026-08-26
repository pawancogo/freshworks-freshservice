import { create } from 'ember-cli-page-object';

export default create({
	scope: '.dirty-route-cancel-confirmation-modal',
	footer: {
		scope: '.ember-modal-footer',
		back: {
			scope: '[data-test-id="modal-cancel"]',
		},
		exit: {
			scope: '[data-test-id="modal-submit"]',
		},
	}
});
