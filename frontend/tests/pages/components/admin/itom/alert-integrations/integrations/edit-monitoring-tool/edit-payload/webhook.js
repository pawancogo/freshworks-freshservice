import { create } from "ember-cli-page-object";

export default create({
	scope: '.ember-modal-dialog',
	payload: {
		scope: 'textarea[name="integration[webhookSamplePayload]"]'
	},
	payloadError: {
		scope: '.form-field--errors'
	},
	update: {
		scope: '[data-test-id="modal-submit"]'
	},
	cancel: {
		scope: '[data-test-id="modal-cancel"]'
	},
	editConfirmation: {
		scope: '.confirmation-side-modal-actions',
		submit: {
			scope: '[data-test-id="cancel-confirmation-submit"]'
		}
	}
});
