import { create } from "ember-cli-page-object";

export default create({
	delete: {
		scope: '[data-test-id="modal-submit"]',
	}
});
