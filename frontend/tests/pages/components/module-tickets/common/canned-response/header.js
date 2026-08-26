import { clickable, create, isVisible } from "ember-cli-page-object";

export default create({
		scope: '[data-test-id="canned-responses-header"]',
		titleVisible: isVisible('[data-test-id="modal-title"]'),
		newBtnVisible: isVisible('[data-test-id="new-btn-link"]'),
		clickNewButton: clickable('[data-test-id="new-btn-link"]')
});
