import {
    create, isVisible, text, clickable, property
  } from 'ember-cli-page-object';

const SELECTORS = {
		'ADD_CHANNELS_MODAL': '.add-channels-modal',
		'FOOTER_SUMMARY': '[data-test-id="footer-summary"]',
		'SELECTION_LIMIT_ERROR': '[data-test-id="selection-limit-error"]',
		'UPDATE_BUTTON': '[data-test-id="modal-submit"]',
		'CANCEL_BUTTON': '[data-test-id="modal-cancel"]',
		'EMPTY_STATE_MESSAGE': '.empty-state .empty-message'
}

export default create({
		scope: SELECTORS.ADD_CHANNELS_MODAL,
		isVisible: isVisible(),
		footerSummaryText: text(SELECTORS.FOOTER_SUMMARY),
		isSelectionLimitErrorVisible: isVisible(SELECTORS.SELECTION_LIMIT_ERROR),
		emptyStateText: text(SELECTORS.EMPTY_STATE_MESSAGE),
		updateButton:{
			scope: SELECTORS.UPDATE_BUTTON,
			click: clickable(),
			isDisabled: property('disabled')
		},
		clickCancelButton: clickable(SELECTORS.CANCEL_BUTTON)
});
