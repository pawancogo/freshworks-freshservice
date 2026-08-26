import {
    create, isVisible, text, clickable, property, collection
  } from 'ember-cli-page-object';

const SELECTORS = {
    'ADD_CHANNELS_DROPDOWN': '[data-test-id="add-channels-dropdown"]',
    "ADD_CHANNELS_OPTIONS": '[data-test-id="add-channels-dropdown"] .ember-power-select-multiple-option ',
    'DROPDOWN_SUMMARY': '[data-test-id="dropdown-summary"]',
    'AUTO_RESPONSE_TOGGLE': '[data-test-id= "auto-response-toggle"] [data-test-checkbox]',
    'SELECTION_LIMIT_ERROR': '[data-test-id="selection-limit-error"]',
    'UPDATE_BUTTON': '[data-test-id="add-channels-submit-button"]',
    'EMPTY_STATE_MESSAGE': '.empty-state .empty-message'
}

export default create({
    dropdown: {
        scope: SELECTORS.ADD_CHANNELS_DROPDOWN,
        isVisible: isVisible()
    },
    options: collection(SELECTORS.ADD_CHANNELS_OPTIONS),
    dropdownSummaryText: text(SELECTORS.DROPDOWN_SUMMARY),
    autoResponse: {
        scope: SELECTORS.AUTO_RESPONSE_TOGGLE,
        isVisible: isVisible(),
        click: clickable()
    },
    updateButton:{
        scope: SELECTORS.UPDATE_BUTTON,
        click: clickable(),
        isDisabled: property('disabled')
    },
    clickCancelButton: clickable(SELECTORS.CANCEL_BUTTON)
});
