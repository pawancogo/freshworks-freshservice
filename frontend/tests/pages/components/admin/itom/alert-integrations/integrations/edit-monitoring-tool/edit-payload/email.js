import { create } from "ember-cli-page-object";

export default create({
	scope: '.ember-modal-dialog',
	from: {
		scope: '[data-test-field-name="from"] input'
	},
	save: {
		scope: '[data-test-id="modal-submit"]'
	},
	cancel: {
		scope: '[data-test-id="modal-cancel"]'
	}
});
