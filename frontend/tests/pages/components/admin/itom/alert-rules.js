import {
	create,
	text,
	count,
	clickOnText,
	clickable,
	hasClass,
	isVisible,
	focusable,
	is
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	ALERT_RULE_TITLE: "[data-test-id='view-alert-title-text']",
	ALERT_RULE_DESCRIPTION: "[data-test-id='view-alert-desc-text']",
	INCIDENT_ADD_CONDITION_BUTTON: ".incident-rule .parent [data-test-id='add-condition']",
	INCIDENT_REMOVE_CONDITION_BUTTON: ".incident-rule .parent [data-test-id='remove-condition']",
	CONDITION_ROW_RESOURCE: ".rule-row .resource",
	CONDITION_ROW_SEVERITY: ".rule-row .severity",
	CONDITION_ROW_METRIC_NAME: ".rule-row .metric_name",
	CONDITION_ROW_ALERT_TAG: ".rule-row .alert_tag",
	CONDITION_ROW_MESSAGE: ".rule-row .message",
	CONDITION_ROW_INTEGRATION_NAME: ".rule-row .integration_name",
	CONDITION_ROW_ADDITIONAL_INFO: ".rule-row .additional_info",

	ACTION_ON_OPTIONS_CHOICE: ".action-text-option .action-choice .ember-power-select-trigger",
	ACTION_ON_OPTIONS_DD_CHOICE: ".action-text-option .action-choice .ember-power-select-option",
	ACTION_ON_OPTIONS_SELECTED: ".action-text-option .action-choice .ember-power-select-selected-item",

	ACTIONS_INCIDENT_GROUP_KEY: ".incident-field-group [data-test-id='textfeild-multiselect-pill']",
	ACTIONS_INCIDENT_DEPARTMENT_KEY: ".incident-field-department [data-test-id='textfeild-multiselect-pill']",
	ACTIONS_INCIDENT_CATEGORY_KEY: ".incident-field-category .fields-container .fs-multiple-option-text[data-test-id='textfeild-multiselect-pill']",
	ACTIONS_INCIDENT_SUB_CATEGORY_KEY: "[data-test-field-name='sub_category'] .form-field--label",
	ACTIONS_INCIDENT_ITEM_CATEGORY_KEY: "[data-test-field-name='item_category'] .form-field--label",

	ACTIONS_INCIDENT_STATUS_KEY: ".incident-field-status [data-test-id='textfeild-multiselect-pill']",
	ACTIONS_INCIDENT_URGENCY_KEY: ".incident-field-urgency [data-test-id='textfeild-multiselect-pill']",
	ACTIONS_INCIDENT_IMPACT_KEY: ".incident-field-impact [data-test-id='textfeild-multiselect-pill']",
	ACTIONS_INCIDENT_PRIORITY_KEY: ".incident-field-priority [data-test-id='textfeild-multiselect-pill']",
	
	ACTIONS_INCIDENT_TAGS_KEY: ".incident-field-tags [data-test-id='textfeild-multiselect-pill']",
	ACTIONS_INCIDENT_NOTE_KEY: ".incident-field-note [data-test-id='textfeild-multiselect-pill']",
	ACTIONS_INCIDENT_SUBJECT_KEY: ".incident-field-subject .fields-container-key [data-test-id='textfeild-multiselect-pill']",
	
	ACTIONS_INCIDENT_GROUP_VALUE: ".field-value-group .ember-power-select-selected-item",
	ACTIONS_INCIDENT_DEPARTMENT_VALUE: ".field-value-department .ember-power-select-selected-item",
	ACTIONS_INCIDENT_CATEGORY_VALUE: ".field-value-category .ember-power-select-selected-item",
	ACTIONS_INCIDENT_SUB_CATEGORY_VALUE: "[data-test-field-name='sub_category'] .ember-power-select-selected-item",
	ACTIONS_INCIDENT_ITEM_CATEGORY_VALUE: "[data-test-field-name='item_category'] .ember-power-select-selected-item",

	ACTIONS_INCIDENT_PRIORITY_VALUE: ".field-value-priority .ember-power-select-selected-item",
	ACTIONS_INCIDENT_IMPACT_VALUE: ".field-value-impact .ember-power-select-selected-item",
	ACTIONS_INCIDENT_URGENCY_VALUE: ".field-value-urgency .ember-power-select-selected-item",
	ACTIONS_INCIDENT_STATUS_VALUE: ".field-value-status .ember-power-select-selected-item",

	ACTIONS_INCIDENT_TAGS_VALUE: ".field-value-tags .ember-power-select-multiple-option",
	ACTIONS_INCIDENT_SUBJECT_VALUE: ".field-value-subject .fs-multiple-option-text",
	ACTIONS_INCIDENT_NOTE_VALUE: ".field-value-note [contenteditable='true']",


	ACTIONS_INCIDENT_GROUP_REMOVE_VALUE: ".field-value-group .ember-power-select-clear-btn",
	ACTIONS_INCIDENT_DEPARTMENT_REMOVE_VALUE: ".field-value-department .ember-power-select-clear-btn",
	ACTIONS_INCIDENT_CATEGORY_REMOVE_VALUE: ".field-value-category .ember-power-select-clear-btn",
	ACTIONS_INCIDENT_SUB_CATEGORY_REMOVE_VALUE: "[data-test-field-name='sub_category'] .ember-power-select-clear-btn",
	ACTIONS_INCIDENT_ITEM_CATEGORY_REMOVE_VALUE: "[data-test-field-name='item_category'] .ember-power-select-clear-btn",

	ACTIONS_INCIDENT_PRIORITY_REMOVE_VALUE: ".field-value-priority .ember-power-select-clear-btn",
	ACTIONS_INCIDENT_IMPACT_REMOVE_VALUE: ".field-value-impact .ember-power-select-clear-btn",
	ACTIONS_INCIDENT_URGENCY_REMOVE_VALUE: ".field-value-urgency .ember-power-select-clear-btn",
	ACTIONS_INCIDENT_STATUS_REMOVE_VALUE: ".field-value-status .ember-power-select-clear-btn",

	ACTIONS_INCIDENT_TAGS_REMOVE_VALUE: ".field-value-tags .ember-power-select-multiple-remove-btn",
	ACTIONS_INCIDENT_SUBJECT_REMOVE_VALUE: ".field-value-subject .fs-multiple-option-remove-btn",

	ACTIONS_INCIDENT_GROUP_REMOVE_ROW: ".incident-field-row-group [data-test-id='remove-condition']",
	ACTIONS_INCIDENT_DEPARTMENT_REMOVE_ROW: ".incident-field-row-department [data-test-id='remove-condition']",
	ACTIONS_INCIDENT_CATEGORY_REMOVE_ROW: ".incident-field-row-category .btn-delete-condition[data-test-id='remove-condition']",

	ACTIONS_INCIDENT_STATUS_REMOVE_ROW: ".incident-field-row-status [data-test-id='remove-condition']",
	ACTIONS_INCIDENT_URGENCY_REMOVE_ROW: ".incident-field-row-urgency [data-test-id='remove-condition']",
	ACTIONS_INCIDENT_IMPACT_REMOVE_ROW: ".incident-field-row-impact [data-test-id='remove-condition']",
	ACTIONS_INCIDENT_PRIORITY_REMOVE_ROW: ".incident-field-row-priority [data-test-id='remove-condition']",
	
	ACTIONS_INCIDENT_TAGS_REMOVE_ROW: ".incident-field-row-tags [data-test-id='remove-condition']",
	ACTIONS_INCIDENT_NOTE_REMOVE_ROW: ".incident-field-row-note [data-test-id='remove-condition']",
	ACTIONS_INCIDENT_SUBJECT_REMOVE_ROW: ".incident-field-row-subject [data-test-id='remove-condition']",
	
	ACTIONS_INCIDENT_ADD_ROW: ".action-incident-container [data-test-id='add-condition']",

	ACTIONS_INCIDENT_DD_ITEM: ".fields-container-key-dropdown .ember-power-select-options .ember-power-select-option",
	ACTIONS_INCIDENT_SEARCH_INPUT: ".fields-container-key-dropdown .fieldsInputEle",

	ACTIONS_INCIDENT_DD_KEY_CHOICES: ".action-incident-container .fields-container .ember-power-select-options",
	ACTIONS_INCIDENT_DD_KEY_FIRST_CHOICE: ".action-incident-container .fields-container .ember-power-select-options [data-option-index='0']"

}

export default create({
	titleText					:		text(SELECTORS.ALERT_RULE_TITLE),
	descriptionText		:		text(SELECTORS.ALERT_RULE_DESCRIPTION),
	incidentRemoveBtnCount : count(SELECTORS.INCIDENT_REMOVE_CONDITION_BUTTON),
	isIncidentAddBtnDisabled:  hasClass('disabled', SELECTORS.INCIDENT_ADD_CONDITION_BUTTON),
	isIncidentRemoveBtnDisabled:  hasClass('disabled', SELECTORS.INCIDENT_REMOVE_CONDITION_BUTTON),
	
	actionDropDownOpen: clickable(SELECTORS.ACTION_ON_OPTIONS_CHOICE),
	actionDropDownChoiceSelect: clickable(SELECTORS.ACTION_ON_OPTIONS_DD_CHOICE),
	actionDropDownChoiceSelectedText: text(SELECTORS.ACTION_ON_OPTIONS_SELECTED),

	actionIncidentSearchInputFocus: focusable(SELECTORS.ACTIONS_INCIDENT_SEARCH_INPUT),
	actionIncidentGroupKeyText: text(SELECTORS.ACTIONS_INCIDENT_GROUP_KEY),
	actionIncidentDepartmentKeyText: text(SELECTORS.ACTIONS_INCIDENT_DEPARTMENT_KEY),
	actionIncidentCategoryKeyText: text(SELECTORS.ACTIONS_INCIDENT_CATEGORY_KEY),
	actionIncidentSubCategoryKeyText: text(SELECTORS.ACTIONS_INCIDENT_SUB_CATEGORY_KEY),
	actionIncidentItemCategoryKeyText: text(SELECTORS.ACTIONS_INCIDENT_ITEM_CATEGORY_KEY),
	actionIncidentImpactKeyText: text(SELECTORS.ACTIONS_INCIDENT_IMPACT_KEY),
	actionIncidentPriorityKeyText: text(SELECTORS.ACTIONS_INCIDENT_PRIORITY_KEY),
	actionIncidentUrgencyKeyText: text(SELECTORS.ACTIONS_INCIDENT_URGENCY_KEY),
	actionIncidentStatusKeyText: text(SELECTORS.ACTIONS_INCIDENT_STATUS_KEY),
	actionIncidentTagsKeyText: text(SELECTORS.ACTIONS_INCIDENT_TAGS_KEY),
	actionIncidentSubjectKeyText: text(SELECTORS.ACTIONS_INCIDENT_SUBJECT_KEY),
	actionIncidentNoteKeyText: text(SELECTORS.ACTIONS_INCIDENT_NOTE_KEY),

	actionIncidentGroupValueText: text(SELECTORS.ACTIONS_INCIDENT_GROUP_VALUE),
	actionIncidentDepartmentValueText: text(SELECTORS.ACTIONS_INCIDENT_DEPARTMENT_VALUE),
	actionIncidentCategoryValueText: text(SELECTORS.ACTIONS_INCIDENT_CATEGORY_VALUE),
	actionIncidentSubCategoryValueText: text(SELECTORS.ACTIONS_INCIDENT_SUB_CATEGORY_VALUE),
	actionIncidentItemCategoryValueText: text(SELECTORS.ACTIONS_INCIDENT_ITEM_CATEGORY_VALUE),
	actionIncidentImpactValueText: text(SELECTORS.ACTIONS_INCIDENT_IMPACT_VALUE),
	actionIncidentPriorityValueText: text(SELECTORS.ACTIONS_INCIDENT_PRIORITY_VALUE),
	actionIncidentUrgencyValueText: text(SELECTORS.ACTIONS_INCIDENT_URGENCY_VALUE),
	actionIncidentStatusValueText: text(SELECTORS.ACTIONS_INCIDENT_STATUS_VALUE),
	actionIncidentTagsValueText: text(SELECTORS.ACTIONS_INCIDENT_TAGS_VALUE),
	actionIncidentSubjectValueText: text(SELECTORS.ACTIONS_INCIDENT_SUBJECT_VALUE),
	actionIncidentNoteValueText: text(SELECTORS.ACTIONS_INCIDENT_NOTE_VALUE),

	actionIncidentGroupRemoveValue: clickOnText(SELECTORS.ACTIONS_INCIDENT_GROUP_REMOVE_VALUE),
	actionIncidentDepartmentRemoveValue: clickOnText(SELECTORS.ACTIONS_INCIDENT_DEPARTMENT_REMOVE_VALUE),
	actionIncidentCategoryRemoveValue: clickOnText(SELECTORS.ACTIONS_INCIDENT_CATEGORY_REMOVE_VALUE),
	actionIncidentSubCategoryRemoveValue: clickOnText(SELECTORS.ACTIONS_INCIDENT_SUB_CATEGORY_REMOVE_VALUE),
	actionIncidentItemCategoryRemoveValue: clickOnText(SELECTORS.ACTIONS_INCIDENT_ITEM_CATEGORY_REMOVE_VALUE),
	actionIncidentImpactRemoveValue: clickOnText(SELECTORS.ACTIONS_INCIDENT_IMPACT_REMOVE_VALUE),
	actionIncidentPriorityRemoveValue: clickOnText(SELECTORS.ACTIONS_INCIDENT_PRIORITY_REMOVE_VALUE),
	actionIncidentUrgencyRemoveValue: clickOnText(SELECTORS.ACTIONS_INCIDENT_URGENCY_REMOVE_VALUE),
	actionIncidentStatusRemoveValue: clickOnText(SELECTORS.ACTIONS_INCIDENT_STATUS_REMOVE_VALUE),
	actionIncidentTagsRemoveValue: clickOnText(SELECTORS.ACTIONS_INCIDENT_TAGS_REMOVE_VALUE),
	actionIncidentSubjectRemoveValue: clickOnText(SELECTORS.ACTIONS_INCIDENT_SUBJECT_REMOVE_VALUE),
	//TODO: Empty note

	actionIncidentGroupRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_GROUP_REMOVE_ROW),
	actionIncidentDepartmentRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_DEPARTMENT_REMOVE_ROW),
	actionIncidentCategoryRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_CATEGORY_REMOVE_ROW),
	actionIncidentSubCategoryRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_SUB_CATEGORY_REMOVE_ROW),
	actionIncidentItemCategoryRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_ITEM_CATEGORY_REMOVE_ROW),
	actionIncidentImpactRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_IMPACT_REMOVE_ROW),
	actionIncidentPriorityRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_PRIORITY_REMOVE_ROW),
	actionIncidentUrgencyRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_URGENCY_REMOVE_ROW),
	actionIncidentStatusRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_STATUS_REMOVE_ROW),
	actionIncidentTagsRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_TAGS_REMOVE_ROW),
	actionIncidentSubjectRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_SUBJECT_REMOVE_ROW),
	actionIncidentNoteRemoveRow: clickOnText(SELECTORS.ACTIONS_INCIDENT_NOTE_REMOVE_ROW),
	
	actionIncidentAddAction: clickable(SELECTORS.ACTIONS_INCIDENT_ADD_ROW),
	actionIncidentAddActionText: text(SELECTORS.ACTIONS_INCIDENT_ADD_ROW),
	actionIncidentAddActionIsDisabled: is(':disabled', SELECTORS.ACTIONS_INCIDENT_ADD_ROW),

	actionIncidentKeyDDChoicesIsOpened: isVisible(SELECTORS.ACTIONS_INCIDENT_DD_KEY_CHOICES),

	actionIncidentKeyDDSelectFirstChoice: clickable(SELECTORS.ACTIONS_INCIDENT_DD_KEY_FIRST_CHOICE)

});