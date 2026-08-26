import {
    create, isVisible, text, clickable, property, collection, attribute
  } from 'ember-cli-page-object';

const SELECTORS = {
    'ADD_CHANNELS_DROPDOWN': '[data-test-id="add-channels-dropdown"]',
    "ADD_CHANNELS_OPTIONS": '[data-test-id="add-channels-dropdown"] .ember-power-select-multiple-option ',
    'BR_RULE_TOGGLE': '[data-test-id="bu-rule-toggle"] [data-test-checkbox]',
    'UPDATE_BUTTON': '[data-test-id="notifications-submit-button"]',
    'NOTIFICATION_CONFIGS': '[data-test-id="notfication-configs"]',
    'CHECKBOX_CONTAINER': '[data-test-id="checkbox-container"]',
    'CHECKBOX_INPUT': '[data-test-id="checkbox-input"]',
	'CHECKBOX_LABEL': '[data-test-id="checkbox-label"]',
    'MANDATE_BR_RULE': '.mandate-bu-rule-wrapper',
    'CONFIGS_TITLE': '[data-test-id="configs-title"]'
}

export default create({
    isMandateBrRuleVisible: isVisible(SELECTORS.MANDATE_BR_RULE),
    brRuleToggle: {
        scope: SELECTORS.BR_RULE_TOGGLE,
        isVisible: isVisible(),
        click: clickable(),
        isToggledOn: property('checked')
    },
    
    updateButton:{
        scope: SELECTORS.UPDATE_BUTTON,
        hasText: text(),
        click: clickable(),
        isDisabled: property('disabled')
    },
    notificationConfigsList: collection(SELECTORS.NOTIFICATION_CONFIGS, {
        title: text(SELECTORS.CONFIGS_TITLE),
        configsList: collection(SELECTORS.CHECKBOX_CONTAINER, {
            input: {
                scope: SELECTORS.CHECKBOX_INPUT,
                name: attribute('id'),
                isChecked: property('checked'),
                click: clickable()
            },
            title: text(SELECTORS.CHECKBOX_LABEL)
        })
    })
});
