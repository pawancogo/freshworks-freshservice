import {
	create,
	fillable,
	text,
	clickable,
	isVisible,
	value,
	triggerable,
	attribute
} from 'ember-cli-page-object';

const addConditionBtn = ".btn-add-condition[data-test-id='add-condition']";
const ruleAttr = ".rule-row .ui-rule-attrs";
const dltConditionBtn = ".btn-delete-condition[data-test-id='remove-condition']";
const firstFieldOption = ".ember-power-select-option.option-level-1[data-option-index='0']";
const firstOption = ".ember-power-select-option[data-option-index='0']";
const secondOption = ".ember-power-select-option[data-option-index='1']";
const secondGroupOption = ".ember-power-select-option[data-option-index='1'][data-group-id='1']";
const thirdGroupOption = ".ember-power-select-option[data-option-index='0'][data-group-id='2']";
const inputField = ".advanced-filter-conditions input.form-field--control";
const applyBtn = ".btn[data-test-id='filter-apply-btn']";
const incompleteErrField = ".error-label";
const resetBtn = ".btn[data-test-id='filter-reset-btn']";
const keyChoiceSelected = ".fields-container-key:not(.condition-options) .key-choice[data-test-id='textfeild-multiselect-container'] button[data-test-id='textfeild-multiselect-pill']";
const operatorSelected = ".fields-container-key.condition-options .key-choice[data-test-id='textfeild-multiselect-container'] button[data-test-id='textfeild-multiselect-pill']";
const optionFieldTrigger = ".ember-basic-dropdown .ember-power-select-trigger.ember-basic-dropdown-trigger.ember-basic-dropdown-trigger--in-place";
const selectedField = "span.ember-power-select-selected-item";
const autocompleteInput = "input.ember-power-select-search-input.ember-power-select-search-input-trigger";
const dateRangeField = ".date-range-field-container .date-range-field";
const selectedKeyChoice = ".key-options[data-test-id='selected-key']";
const expandedInputField = "input.fieldsInputEle[aria-expanded='true']";
const dropdown = "[data-test-id='rule-field-dropdown-list']";

export default create({
	clickAddCondtion: clickable(addConditionBtn),
	isRuleAttrVisible: isVisible(ruleAttr),
	clickDltCondition: clickable(dltConditionBtn),
	clickFirstFieldOption: clickable(firstFieldOption),
	clickFirstOption: clickable(firstOption),
	clickSecondOption: clickable(secondOption),
	fillInputField: fillable(inputField),
	inputFieldVal: value(inputField),
	clickFilterApplyBtn: clickable(applyBtn),
	isErrorFieldVisible: isVisible(incompleteErrField),
	clickResetBtn: clickable(resetBtn),
	isKeyChoiceSelected: isVisible(keyChoiceSelected),
	isOperatorSelected: isVisible(operatorSelected),
	clickOptionFieldTrigger: clickable(optionFieldTrigger),
	selectedFieldVal: text(selectedField),
	fillAutocompleteInput: fillable(autocompleteInput),
	isDateRangeFieldVisible: isVisible(dateRangeField),
	selectedKeyChoiceVal: text(selectedKeyChoice),
	isDropdownVisible: isVisible(dropdown),
	hasDropdownContent: text(dropdown),
	arrowDownChoices: triggerable('keydown', expandedInputField, { eventProperties: { key: 'ArrowDown' } }),
	arrowUpChoices: triggerable('keydown', expandedInputField, { eventProperties: { key: 'ArrowUp' } }),
	triggerKeydownEscape: triggerable('keydown', expandedInputField, { eventProperties: { key: 'Escape' } }),
	selectChoiceOnEnter: triggerable('keydown', expandedInputField, { eventProperties: { key: 'Enter' } }),
	focusOptionMouseEnter: triggerable('mouseenter', secondOption),
	focusOutOptionMouseLeave: triggerable('mouseleave', secondOption),
	ThirdFieldOption: {
		scope: thirdGroupOption,
		isCurrent: attribute('data-current')
	},
	secondFieldGroupOption: {
		scope: secondGroupOption,
		isCurrent: attribute('data-current')
	},
	secondFieldOption: {
		scope: secondOption,
		isCurrent: attribute('data-current')
	},
	firstOption: {
		scope: firstOption,
		isCurrent: attribute('data-current')
	}
});
