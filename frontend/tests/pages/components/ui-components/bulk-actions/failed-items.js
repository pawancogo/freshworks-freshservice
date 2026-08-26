import { clickable, collection, create, isVisible, text } from "ember-cli-page-object";

export default create({
	scope: '.bulk-actions-failed-modal',
	isModalTitleVisible: isVisible('#modal-title'),
	modalTitleText: text('#modal-title'),
	errorHeadings: collection('[data-test-id="error-heading"]'),
	failedItemBtnLinks: collection('[data-test-id="failed-item-btn-link"]', {
			detail: text('[data-test-id="item-details"]'),
			status: text('[data-test-id="item-status"]'),
	}),
	clickCloseIcon: clickable('[data-test-id="ember-modal-close"]')
})
