import { create, isVisible, isPresent, attribute, count,
	clickable, fillable, collection, value, property } from 'ember-cli-page-object';

const SELECTORS = {
  FIELD: '.fieldset-wrapper .form-field',
	DROPDOWN: '.ember-basic-dropdown',
	DROPDOWN_CONTENT: '.ember-basic-dropdown-content',
	DEFAULT_FIELD: {
		CATEGORY: '[formserv-field-name="category"]',
		SUB_CATEGORY: '[formserv-field-name="subCategory"]',
		ITEM_CATEGORY: '[formserv-field-name="itemCategory"]',
		PRIORITY_FIELD: '[data-test-field-name="priority"].priority-field',
		PRIORITY_COLOR_TAG: '[data-test-field-name="priority"].priority-field .priority-option-color',
		PRIORITY_FIELD_TRIGGER: '[data-test-field-name="priority"].priority-field .ember-power-select-trigger',
		PRIORITY_DD_OPTION_COLOR_TAG: '[data-test-field-name="priority"].priority-field .priority-option-color'
	},
	CUSTOM_FIELD: {
		TEXT: '[formserv-field-name="customFields.custom_text"] input',
		PARA: '[formserv-field-name="customFields.custom_paragraph"] textarea',
		CHECKBOX: '[formserv-field-name="customFields.custom_checkbox"] input',
		NUMBER: '[formserv-field-name="customFields.custom_number"] input',
		DECIMAL: '[formserv-field-name="customFields.custom_decimal"] input',
	},
	BTN_UPDATE: '[data-test-id="problem-property-form-submit"]',
	ERROR_FIELD: '.form-field.form-field--has-errors',
	DUE_BY_BTN_CLEAR: '[data-test-field-name="customFields.custom_date"] button.btn',
}

export default create({
	fields: collection(SELECTORS.FIELD, {
		name: attribute('formserv-field-name')
	}),

	textFieldVal: value(SELECTORS.CUSTOM_FIELD.TEXT),
	paraFieldVal: value(SELECTORS.CUSTOM_FIELD.PARA),
	checkBoxFieldVal: property('checked', SELECTORS.CUSTOM_FIELD.CHECKBOX),
	numberFieldVal: value(SELECTORS.CUSTOM_FIELD.NUMBER),
	decimalFieldVal: value(SELECTORS.CUSTOM_FIELD.DECIMAL),
	isUpdateButtonDisabled: attribute('disabled',SELECTORS.BTN_UPDATE),

	isCategoryVisible: isVisible(SELECTORS.DROPDOWN, {scope: SELECTORS.DEFAULT_FIELD.CATEGORY}),
	isSubCategoryVisible: isVisible(SELECTORS.DROPDOWN, {scope: SELECTORS.DEFAULT_FIELD.SUB_CATEGORY}),
	isItemCategoryVisible: isVisible(SELECTORS.DROPDOWN, {scope: SELECTORS.DEFAULT_FIELD.ITEM_CATEGORY}),

	fillCustomText: fillable(SELECTORS.CUSTOM_FIELD.TEXT),
	fillCustomPara: fillable(SELECTORS.CUSTOM_FIELD.PARA),
	toggleCustomCheckBox: clickable(SELECTORS.CUSTOM_FIELD.CHECKBOX),
	fillCustomNumber: fillable(SELECTORS.CUSTOM_FIELD.NUMBER),
	fillCustomDecimal: fillable(SELECTORS.CUSTOM_FIELD.DECIMAL),

	hasErrorField: isPresent(SELECTORS.ERROR_FIELD),
	errorFieldCount: count(SELECTORS.ERROR_FIELD),
	errorField: collection(SELECTORS.ERROR_FIELD, {
		name: attribute('formserv-field-name')
	}),

	update: clickable(SELECTORS.BTN_UPDATE),
	isDueByDateClearOptionVisible: isPresent(SELECTORS.DUE_BY_BTN_CLEAR),

	clickPriorityDropdown: clickable(SELECTORS.DEFAULT_FIELD.PRIORITY_FIELD_TRIGGER),
	isPriorityVisible: isVisible(SELECTORS.DEFAULT_FIELD.PRIORITY_FIELD),
	isPriorityColorTagVisible: isVisible(SELECTORS.DEFAULT_FIELD.PRIORITY_COLOR_TAG),
	isPriorityDropdownVisible: isVisible(SELECTORS.DROPDOWN_CONTENT, {scope: SELECTORS.DEFAULT_FIELD.PRIORITY_FIELD}),
	isPriorityDdOptionColorTagVisible: isVisible(SELECTORS.PRIORITY_DD_OPTION_COLOR_TAG, {scope: SELECTORS.DEFAULT_FIELD.PRIORITY_FIELD})
});
