import { create } from "ember-cli-page-object";

export default create({
	scope: '.ember-modal-dialog',
	reopenInterval: {
		scope: '[data-test-field-name="reopen_interval"] input'
	},
	aggregationInterval: {
		scope: '[data-test-field-name="aggregation_interval"] input'
	},
	resetAcknowledgeOn: {
		scope: '#toggle-switch-resetAcknowledgeOnReopen'
	},
	storePayload: {
		scope: '#toggle-switch-displayRawPayload'
	},
	save: {
		scope: '[data-test-id="modal-submit"]'
	}
});
