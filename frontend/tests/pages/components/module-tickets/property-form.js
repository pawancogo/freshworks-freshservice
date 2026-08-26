import { attribute, create, isVisible, clickable, count, text, value, fillable, contains } from 'ember-cli-page-object';

const SELECTORS = {
		FIELD: '.fieldset-wrapper .form-field',
		DROPDOWN: '.ember-basic-dropdown',
		DROPDOWN_CONTENT: '.ember-basic-dropdown-content',
		DEFAULT_FIELD: {
			PRIORITY_FIELD: '[data-test-field-name="priority"].priority-field',
			PRIORITY_COLOR_TAG: '[data-test-field-name="priority"].priority-field .priority-option-color',
			PRIORITY_FIELD_TRIGGER: '[data-test-field-name="priority"].priority-field .ember-power-select-trigger',
			PRIORITY_DD_OPTION_COLOR_TAG: '[data-test-field-name="priority"].priority-field .priority-option-color',
			SOURCE_FIELD: '[data-test-field-name="source"]',
			CUSTOM_FIELD: '[data-test-field-name="customFields.cust_text"]',
			SOURCE_FIELD_TRIGGER: '[data-test-field-name="source"] .ember-power-select-trigger',
			TYPE_FIELD: '[data-test-field-name="type"] .ember-power-select-trigger',
			AGENT_FIELD: '[data-test-field-name="responderId"]',
			AGENT_FIELD_TRIGGER: '[data-test-field-name="responderId"] .ember-power-select-trigger',
		},
		FORM_SUBMIT: '[data-test-id="ticket-property-form-submit"]',
		FREDDY_SUGGESTION_BANNER: '.tfs-toggle-suggestion',
		FREDDY_SUGGESTED_FIELDS: '.ticket-property-form [tfs-suggested-field]',
		TOGGLE_SWITCH: '.tfs-toggle-suggestion .toggle-switch .ember-checkbox',
		FREDDY_SUGGESTED_CARD: '.freddy-suggestions-fields-card',
		FREDDY_SUGGESTION_TITLE: '.tfs-toggle-suggestion .switch-title-container .switch-title',
		CUSTOM_TEXT_FIELD: '[data-test-field-name="customFields.cust_text"] input',
		CUSTOM_PARA_FIELD: '[data-test-field-name="customFields.cust_para"] textarea',
		CUSTOM_CHECKBOX_FIELD: '[data-test-field-name="customFields.cust_cb"] input',
		CUSTOM_NUM_FIELD: '[data-test-field-name="customFields.cust_number"] input',
		CUSTOM_DECI_FIELD: '[data-test-field-name="customFields.cust_decimal"] input',
		CUSTOM_SEC2_TEXT_FIELD: '[data-test-field-name="customFields.sec_2_text_1"] input',
		CUSTOM_TEXT1_FIELD: '[data-test-field-name="customFields.cust_1"] input',
		TOGGLE_FIELD_SUGGESTIONS: '.field-suggestions-switch input'
}

export default create({
	clickPriorityDropdown: clickable(SELECTORS.DEFAULT_FIELD.PRIORITY_FIELD_TRIGGER),
	isCustomFieldVisible: isVisible(SELECTORS.DEFAULT_FIELD.CUSTOM_FIELD),
	isSourceFieldVisible: isVisible(SELECTORS.DEFAULT_FIELD.SOURCE_FIELD),
	sourceFieldText: text(SELECTORS.DEFAULT_FIELD.SOURCE_FIELD_TRIGGER),
	isSourceFieldDisabled: attribute('aria-disabled', SELECTORS.DEFAULT_FIELD.SOURCE_FIELD_TRIGGER),
	isTypeFieldDisabled: attribute('aria-disabled', SELECTORS.DEFAULT_FIELD.TYPE_FIELD),
	clickSourceDropdown: clickable(SELECTORS.DEFAULT_FIELD.SOURCE_FIELD_TRIGGER),
	isPriorityVisible: isVisible(SELECTORS.DEFAULT_FIELD.PRIORITY_FIELD),
	isPriorityColorTagVisible: isVisible(SELECTORS.DEFAULT_FIELD.PRIORITY_COLOR_TAG),
	isPriorityDropdownVisible: isVisible(SELECTORS.DROPDOWN_CONTENT, {scope: SELECTORS.DEFAULT_FIELD.PRIORITY_FIELD}),
	isPriorityDdOptionColorTagVisible: isVisible(SELECTORS.PRIORITY_DD_OPTION_COLOR_TAG, {scope: SELECTORS.DEFAULT_FIELD.PRIORITY_FIELD}),

	clickTypeField: clickable(SELECTORS.DEFAULT_FIELD.TYPE_FIELD),
	typeFieldText: text(SELECTORS.DEFAULT_FIELD.TYPE_FIELD),
	fillCustomSec2TextField: fillable(SELECTORS.CUSTOM_SEC2_TEXT_FIELD),
	fillCustomText1FieldValue: fillable(SELECTORS.CUSTOM_TEXT1_FIELD),

	clickFormSubmit: clickable(SELECTORS.FORM_SUBMIT),

	clickFreddySuggestionBanner: clickable(SELECTORS.FREDDY_SUGGESTION_BANNER),
	updateButtonText: text(SELECTORS.FORM_SUBMIT),
	isFreddySuggestedBannerVisible: isVisible(SELECTORS.FREDDY_SUGGESTION_BANNER),
	freddySuggestionHighlightedFieldsCount: count(SELECTORS.FREDDY_SUGGESTED_FIELDS),
	freddySuggestedPopOverCardCount: count(SELECTORS.FREDDY_SUGGESTED_CARD),
	freddySuggestionTitle: contains(SELECTORS.FREDDY_SUGGESTION_TITLE),
	toggleSuggestion: clickable(SELECTORS.TOGGLE_SWITCH),

	isAgentFieldVisible: isVisible(SELECTORS.DEFAULT_FIELD.AGENT_FIELD),
	isAgentFieldDisabled: attribute('aria-disabled', SELECTORS.DEFAULT_FIELD.AGENT_FIELD_TRIGGER),
	customTextFieldValue: value(SELECTORS.CUSTOM_TEXT_FIELD),
	customParaFieldValue: value(SELECTORS.CUSTOM_PARA_FIELD),
	customCheckboxFieldValue: value(SELECTORS.CUSTOM_CHECKBOX_FIELD),
	customNumberFieldValue: value(SELECTORS.CUSTOM_NUM_FIELD),
	customDecimalFieldValue: value(SELECTORS.CUSTOM_DECI_FIELD),
	toggleFieldSuggestions: clickable(SELECTORS.TOGGLE_FIELD_SUGGESTIONS),
	triggerAgentDropdown: clickable('[formserv-field-name="responderId"] .ember-basic-dropdown-trigger'),
	isAssignAgentUsingPolicyButtonVisible: isVisible('.assign-using-policy-btn.ember-power-select-option'),
});

