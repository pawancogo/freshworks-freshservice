import { create, isVisible, isPresent, attribute, count,
	clickable, fillable, collection, value, property } from 'ember-cli-page-object';

const SELECTORS = {
	PROPERTY_FORM: '[data-test-id="change-property-form"]',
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
		PRIORITY_DD_OPTION_COLOR_TAG: '[data-test-field-name="priority"].priority-field .priority-option-color',
		STATUS_FIELD: '[data-test-field-name="status"]',
		STATUS_FIELD_TRIGGER: '[data-test-field-name="status"] .ember-power-select-trigger',
		STATUS_FIELD_OPTIONS: '[data-test-field-name="status"] .ember-power-select-option',
		PLANNED_START_DATE_CLEAR: '[data-test-field-name="plannedStartDate"] .date-time-picker-wrapper button',
		PLANNED_END_DATE_CLEAR: '[data-test-field-name="plannedEndDate"] .date-time-picker-wrapper button'
	},
	CUSTOM_FIELD: {
		TEXT: '[formserv-field-name="customFields.custom_text"] input',
		PARA: '[formserv-field-name="customFields.custom_paragraph"] textarea',
		CHECKBOX: '[formserv-field-name="customFields.custom_checkbox"] input',
		NUMBER: '[formserv-field-name="customFields.custom_number"] input',
		DECIMAL: '[formserv-field-name="customFields.custom_decimal"] input',
		CUSTOM_TEXT_FIELD: '[formserv-field-name="customFields.custom_text"] input',
		CUSTOM_PARAGRAPH_FIELD: '[formserv-field-name="customFields.custom_paragraph"] textarea',
		CUSTOM_CHECKBOX_FIELD: '[formserv-field-name="customFields.custom_checkbox"] input',
		CUSTOM_NUMBER_FIELD: '[formserv-field-name="customFields.custom_number"] input',
	},
	BTN_UPDATE: '[data-test-id="change-property-form-submit"]',
	ERROR_FIELD: '.form-field.form-field--has-errors',
	DUE_BY_BTN_CLEAR: '[data-test-field-name="customFields.date_field"] button.btn',
}

export default create({
	isPropertyFormVisible: isVisible(SELECTORS.PROPERTY_FORM),

	fields: collection(SELECTORS.FIELD, {
		name: attribute('formserv-field-name')
	}),

	textFieldVal: value(SELECTORS.CUSTOM_FIELD.TEXT),
	paraFieldVal: value(SELECTORS.CUSTOM_FIELD.PARA),
	checkBoxFieldVal: property('checked', SELECTORS.CUSTOM_FIELD.CHECKBOX),
	numberFieldVal: value(SELECTORS.CUSTOM_FIELD.NUMBER),
	decimalFieldVal: value(SELECTORS.CUSTOM_FIELD.DECIMAL),
	customTextFieldVal: value(SELECTORS.CUSTOM_FIELD.CUSTOM_TEXT_FIELD),
	customParaFieldVal: value(SELECTORS.CUSTOM_FIELD.CUSTOM_PARAGRAPH_FIELD),
	customCheckBoxFieldVal: property('checked', SELECTORS.CUSTOM_FIELD.CUSTOM_CHECKBOX_FIELD),
	customNumberFieldVal: value(SELECTORS.CUSTOM_FIELD.CUSTOM_NUMBER_FIELD),
	isUpdateButtonDisabled: attribute('disabled', SELECTORS.BTN_UPDATE),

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
	isPriorityDdOptionColorTagVisible: isVisible(SELECTORS.PRIORITY_DD_OPTION_COLOR_TAG, {scope: SELECTORS.DEFAULT_FIELD.PRIORITY_FIELD}),

	isStatusVisible: isVisible(SELECTORS.DEFAULT_FIELD.STATUS_FIELD),
	clickStatusDropdown: clickable(SELECTORS.DEFAULT_FIELD.STATUS_FIELD_TRIGGER),
	statusOptionsCount: count(SELECTORS.DEFAULT_FIELD.STATUS_FIELD_OPTIONS),

	clearPlannedStartDate: clickable(SELECTORS.DEFAULT_FIELD.PLANNED_START_DATE_CLEAR),
	clearPlannedEndDate: clickable(SELECTORS.DEFAULT_FIELD.PLANNED_END_DATE_CLEAR),

	isRiskDisabled: attribute('aria-disabled', '[data-test-field-name="risk"] .ember-basic-dropdown-trigger'),
});
