import { clickable, create, isVisible, count } from 'ember-cli-page-object';

const SELECTORS = {
	MORE_BTN: '[data-test-id="change-quick-action-more-trigger"]',
	EDIT_BTN: '[data-test-id="btn-edit-changes"]',
	EDIT_SIDE_MODAL: '.changes-edit-form-container'
}

export default create({
	quickActions: {
		SELECTORS: SELECTORS,
		exists: isVisible('[data-test-id="change-quick-actions-bar"]'),
		moreActionExist: isVisible('[data-test-id="change-quick-action-more-dropdown"]'),
		moreActionDropdownExist: isVisible('.more-actions-menu'),
		printActionExist: isVisible('[data-test-id="print-btn"]'),
		editFormVisible: isVisible(SELECTORS.EDIT_SIDE_MODAL),
		closeBtnExists: isVisible('[data-test-id="change-quick-action-close-btn"]'),

		clickPrintBtn: clickable('[data-test-id="print-btn"]'),
		clickMoreBtn: clickable(SELECTORS.MORE_BTN),
		clickEditBtn: clickable(SELECTORS.EDIT_BTN),
		clickCloseBtn: clickable('[data-test-id="change-quick-action-close-btn"]'),

		moreDropdownItemsCount: count('[data-test-id="change-quick-action-more-dropdown"] [role="menuitem"]'),
	}
});
