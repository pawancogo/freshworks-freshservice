import {
	create,
	text,
	property,
	clickable,
	isPresent,
	fillable,
	hasClass,
	value
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	ADVANCED_SETTINGS_TITLE: "[data-test-id='adv-settings-title']",
	ADVANCED_SETTINGS_HELPTEXT: "[data-test-id='adv-settings-helptext']",
	ADVANCED_SETTINGS_REOPEN_TITLE: "[data-test-id='alert-reopen-title']",
	ADVANCED_SETTINGS_REOPEN_HELPTEXT1: "[data-test-id='alert-reopen-helptext1']",
	ADVANCED_SETTINGS_REOPEN_HELPTEXT2: "[data-test-id='alert-reopen-helptext2']",
	ADVANCED_SETTINGS_REOPEN_HELPTEXT3: "[data-test-id='alert-reopen-helptext3']",
	ADVANCED_SETTINGS_REOPEN_SAVE: "[data-test-id='alert-reopen-save']",
	ADVANCED_SETTINGS_REOPEN_CANCEL: "[data-test-id='alert-reopen-cancel']",
	ADVANCED_SETTINGS_REOPEN_ACK_CHECKBOX: "[data-test-id='reset-ack-on-reopen']",

	ADVANCED_SETTINGS_AGGREGATION_TITLE: "[data-test-id='alert-aggregation-title']",
	ADVANCED_SETTINGS_AGGREGATION_HELPTEXT1: "[data-test-id='alert-aggregation-helptext1']",
	ADVANCED_SETTINGS_AGGREGATION_HELPTEXT2: "[data-test-id='alert-aggregation-helptext2']",

	ADVANCED_SETTINGS_REOPEN_DROPDOWN: ".ember-basic-dropdown-trigger",
	ADVANCED_SETTINGS_REOPEN_DROPDOWN_FIRST_CHOICE: ".ember-power-select-options [data-option-index='0']",
	ADVANCED_SETTINGS_REOPEN_INTERVAL: ".ember-power-select-selected-item",

	REOPEN_INTERVAL_TYPE_DROPDOWN: '.re-open-interval-choice',
  ERROR_MSG:"[data-test-id='reopen-interval-container'] .form-field--errors",
  REOPEN_INTERVAL_INPUT:"[data-test-id='reopen-interval-input'] input",
	AGGREGATION_INTERVAL_INPUT: "[data-test-id='aggregation-interval-input'] input",
	ADVANCED_SETTINGS_SAVE_BTN:'.btn.btn-primary',
}

export default create({
	titleText: text(SELECTORS.ADVANCED_SETTINGS_TITLE),
	subtitleText: text(SELECTORS.ADVANCED_SETTINGS_HELPTEXT),

	reopenTitleText: text(SELECTORS.ADVANCED_SETTINGS_REOPEN_TITLE),
	reopenHelptext1Text: text(SELECTORS.ADVANCED_SETTINGS_REOPEN_HELPTEXT1),
	reopenHelptext2Text: text(SELECTORS.ADVANCED_SETTINGS_REOPEN_HELPTEXT2),
	reopenHelptext3Text: text(SELECTORS.ADVANCED_SETTINGS_REOPEN_HELPTEXT3),
	reopenSaveButtonText: text(SELECTORS.ADVANCED_SETTINGS_REOPEN_SAVE),
	reopenCancelButtonText: text(SELECTORS.ADVANCED_SETTINGS_REOPEN_CANCEL),
	reopenIntervalText: text(SELECTORS.ADVANCED_SETTINGS_REOPEN_INTERVAL),
  errorMsg: text(SELECTORS.ERROR_MSG),

	aggregationTitleText: text(SELECTORS.ADVANCED_SETTINGS_AGGREGATION_TITLE),
	aggregationHelptext1Text: text(SELECTORS.ADVANCED_SETTINGS_AGGREGATION_HELPTEXT1),
	aggregationHelptext2Text: text(SELECTORS.ADVANCED_SETTINGS_AGGREGATION_HELPTEXT2),

	isReopenAckChecked: property("checked", SELECTORS.ADVANCED_SETTINGS_REOPEN_ACK_CHECKBOX),

	clickReopenCheckbox: clickable(SELECTORS.ADVANCED_SETTINGS_REOPEN_ACK_CHECKBOX),
	clickReopenDropdown: clickable(SELECTORS.ADVANCED_SETTINGS_REOPEN_DROPDOWN),
	clickReopenDDFirstChoice: clickable(SELECTORS.ADVANCED_SETTINGS_REOPEN_DROPDOWN_FIRST_CHOICE),
  clickReOpenIntervalDropdown: clickable(SELECTORS.REOPEN_INTERVAL_TYPE_DROPDOWN),

	isReOpenIntervalDropdownPresent: isPresent(SELECTORS.REOPEN_INTERVAL_TYPE_DROPDOWN),
  reOpenIntervalInput:{
		scope: SELECTORS.REOPEN_INTERVAL_INPUT,
		value:value(),
		fillInput: fillable()
	},
	aggregationIntervalInput:{
		scope: SELECTORS.AGGREGATION_INTERVAL_INPUT,
		value:value(),
		fillInput: fillable()
	},
	saveBtn:{
		scope: SELECTORS.ADVANCED_SETTINGS_SAVE_BTN,
		isDisabled: hasClass('disabled')
	}
});