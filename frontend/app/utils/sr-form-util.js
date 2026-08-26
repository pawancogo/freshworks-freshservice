import { buildValidations, validator } from 'ember-cp-validations';
import { computed } from '@ember/object';
import { isArray } from '@ember/array';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import moment from 'moment';

import { APPLICATION_FIELD_VALIDATORS as VALIDATORS } from 'freshservice/constants/purchase-orders/add-to-inventory';
import { EMAIL_REGEX } from 'freshservice/constants/app-constants';
import populateCustomFieldValidations from 'freshservice/utils/form-field-utils/custom-field-validation'; 
import { KEYWORDS } from 'freshservice/constants/service-requests/common';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';

// NOTE: Used for content field labels as the HTML content saved in the formserv are double unescaped
const convertToHTML = function(content) {
	let div = document.createElement('div');
	div.innerHTML = content;
	div.innerHTML = div.innerText;
	return div.innerHTML;
}

/** Sanitizing Value:
	Setting the value as undefined instead of null or empty string, 
		since the null is considered as actual value in turn considered as a dirty attribute,
		but in the use case here is actully not a dirty attribute */ 
const sanitizeValue = function(value) {
	return (value === null || value === '' || (isArray(value) && value.length === 0)) ? undefined : value;
}

const isDateField = function (fields, property) {
	let fieldType = fields.findBy('name', property.replace('customField.', ''))?.inputType;
	return (fieldType?.includes('date'))
}

const getFlatFields = function(fields) {
	let flatFields = deepCloneNestedObject(fields);

	let updateAsFlatFields = (arrFields) => {	
		arrFields?.forEach(_field => {
			if(_field.fields?.length) {
				flatFields = flatFields.concat(_field.fields);
				updateAsFlatFields(_field.fields);
			} 
		});
	}

	updateAsFlatFields(fields);

	return flatFields;
}

const addValidations = function({model, fields, isParentItem, shouldValidateAttachment, isLoanerItemRequest, isAddItemRequest, forEdit, currentAccount, shouldValidateWorkspace}) {
	let csFields = fields.filter(field => field.id !== undefined);
	let validationsJson = populateCustomFieldValidations(csFields, {shouldIncludeCustomFieldInName: isParentItem});

	let shouldValidateDefaultFields = !forEdit && !isAddItemRequest;
	isParentItem && shouldValidateDefaultFields && _addTicketFieldValidation(validationsJson, fields, currentAccount); 
	isParentItem && shouldValidateDefaultFields && _populateReqFieldValidation(validationsJson); 
	isParentItem && shouldValidateDefaultFields && shouldValidateWorkspace && _populateWorkspaceFieldValidation(validationsJson);
	shouldValidateAttachment && _attachmentValidation(validationsJson);
	isLoanerItemRequest && _populateLoanerFieldValidations(validationsJson, model, forEdit);

	let Validations = buildValidations(validationsJson);
	model.reopen(Validations);
}

const EMAIL_VALIDATION_CONFIG = { 
	type: 'email', 
	allowNonTld: true,
	extractFrom: 'details', 
	minTldLength: 2, 
	regex: EMAIL_REGEX 
};

function _addTicketFieldValidation(validationJSON, fields, currentAccount) {
	if(currentAccount && currentAccount.hasTempFeature('service_request_description')) {
		let descriptionField  = fields.find((field) => field.name === 'description')
		if(descriptionField && descriptionField.required && descriptionField.editable) {
			validationJSON['description'] = [validator('presence', true)]
		}
	}
}

function _populateReqFieldValidation(validationJSON) {
	validationJSON['email'] = [
		VALIDATORS['default'](),
		validator('custom-email', { ...EMAIL_VALIDATION_CONFIG,
			disabled: computed(`model.email`, function() {
				return this.model.email?.email !== undefined
			}) 
		})
	];
	validationJSON['requestedFor'] = [
		validator('presence', {
			messageKey: 'fs.validation.required',
			presence: computed(`model.showRequestFor`, function () {
				return this.model.showRequestFor
			})
		}),
		validator('custom-email', { ...EMAIL_VALIDATION_CONFIG,
			disabled: computed(`model.requestedFor`, function() {
				return this.model.requestedFor?.email !== undefined
			}) 
		})
	];

	validationJSON['ccEmails'] = [validator('custom-email', { ...EMAIL_VALIDATION_CONFIG, multiple: true })];
			

	return validationJSON;
}

function _populateWorkspaceFieldValidation(validationJSON) {
	validationJSON['workspaceId'] = [
		validator('presence', {
			messageKey: 'fs.validation.required',
			presence: true
		})
	];

	return validationJSON;
}

function _populateLoanerFieldValidations(validationJSON, model, forEdit) {
	let fromDateOptions;

	if (forEdit) {
		let initialFromDate = moment(model.changedAttributes().fromDate ? model.changedAttributes().fromDate[0] : model.fromDate);
		fromDateOptions = {
			onOrAfter: initialFromDate.lang('en').format(),
			precision: 'minute'
		}
	} else {
		fromDateOptions = {
			after: 'now',
			precision: 'minute'
		}
	}
	

	validationJSON['fromDate'] = [
		validator('presence', true),
		validator('date', {
			...fromDateOptions,
			message(type, value, obj ) {
				if (type === 'after') {
					obj.messageKey = 'fs.request_items.catalog_detail.validation.from_time_after'
				}
				else if (type === 'onOrAfter') {
					obj.messageKey = 'fs.request_items.catalog_detail.validation.from_edit_after'
				}
			}
		})
	];
	validationJSON['toDate'] = [
		validator('presence', true),
		validator('date', {
			before: computed('model.{fromDate,toDate}', function() { 
				if(!this.model.toDate || (moment(this.model.toDate).isAfter(this.model.fromDate))) return false;
				else return true
			}),
			message(type, value, obj ) {
				if (type === 'before') {
					obj.messageKey = 'fs.request_items.catalog_detail.validation.to_date_before'
				}
			}
		})
	];
}

function _attachmentValidation(validationJSON) {
	validationJSON['attachments'] = validator('attachment-validator', {
		cloudAttachmentAttributeName: 'cloudAttachments',
		messageKey: 'fs.validation.attachment_required'
	});
}

/*
	field name is appended with a dummy string to prevent the attributes overriding the ember data's prototype attributes
	Eg: 
		field names like "id", "store" will cause problem rendering the form
		field names like "save", "reopen" will cause problem on form save and validation
*/
function prependConstantOnFieldName(field, formId) {
	field.name = KEYWORDS.PREFIX + field.name;
	field.fields?.forEach(childField => prependConstantOnFieldName(childField, formId))
}

/*	For nested fields, field IDs can be duplicated across different service items when the same nested field
		configuration is reused (e.g., main item and additional items having the same nested field structure).
		This causes collision in Ember Data store where the second field push overwrites the first,
		breaking the parent-child relationship and causing nested dropdowns to not open.
		To fix this, field IDs are prepended with formId to make them unique across service items.
*/
function prependFormIdToFieldId(field, formId) {
	field.id = `${formId}-${field.id}`;

	// Update dependent_ids.field references for section fields
	field.choices?.forEach(choice => {
		if (choice.dependent_ids?.field) {
			choice.dependent_ids.field = choice.dependent_ids.field.map(
				depFieldId => `${formId}-${depFieldId}`
			);
		}
	});

	// Update section_info field IDs for dynamic section fields
	if (field.field_options?.section_info) {
		let sectionInfo = JSON.parse(field.field_options.section_info);
		sectionInfo.forEach(section => {
			section.sectionFields = section.sectionFields.map(
				fieldId => `${formId}-${fieldId}`
			);
		});
		field.field_options.section_info = JSON.stringify(sectionInfo);
	}

	field.fields?.forEach(childField => {
		// Also update parent_id reference to match the new parent ID format
		if (childField.parent_id) {
			childField.parent_id = `${formId}-${childField.parent_id}`;
		}
		prependFormIdToFieldId(childField, formId);
	});
}

/*	For the nested field, choice IDs are generated by FS backend (Admin Page Service Item save) unlike by FormServ in usual cases
		This choice IDs format have possibilities of duplicates when two or more similar nested field choices are present in different nested fields
		To have unique choice IDs for nested fields, the choice id is combined with fieldId
		https://support.freshdesk.com/a/tickets/12956577

		* Reason for Handling this in FE:
			The processing is handled in Frontend instead of backend because if the same process have to happen in BE,
			the additional items API might get the impact in performance. But in frontend, this processing happens only
			when displaying the form.
*/
function updateNestedChoiceWithFormId(field) {
	if (field.field_options.dependent === 'true') {
		let parentFieldId = field.id;
		updateCh(field, parentFieldId)
	}
	else {
		field.fields?.forEach(childField => updateNestedChoiceWithFormId(childField));
	}
}

function updateCh(field, parentFieldId) {
	field.choices.forEach(ch => {
		ch.id = `${parentFieldId}-${ch.id}`;
		ch.dependent_ids.choice = ch.dependent_ids.choice?.map(depCh => {
			return `${parentFieldId}-${depCh}`;
		});
	});

	field.fields?.forEach((nestedField) => updateCh(nestedField, parentFieldId));
}

/*	Choice labels may be stored HTML-entity-encoded (e.g. "A &amp; B") in the backend.
	PowerSelect's default matcher searches against the raw `label` property, so "&amp;"
	never matches a user typing "&". Unescape labels here — before pushPayload — so search
	works correctly. `value` is intentionally left as the raw stored string so that the
	save/restore round-trip (choice.value == savedModelValue) stays correct for existing SRs.
*/
function unescapeChoiceLabels(field) {
	field.choices?.forEach(choice => {
		if (choice.label) {
			choice.label = unEscapeSpecialChars(choice.label);
		}
	});
	field.fields?.forEach(childField => unescapeChoiceLabels(childField));
}

function getUpdatedCustomFields(item) {
	let customFields = deepCloneNestedObject(item.customFields);
	customFields.forEach((field) => {
		prependFormIdToFieldId(field, item.formId);
		prependConstantOnFieldName(field, item.formId);
		updateNestedChoiceWithFormId(field);
		unescapeChoiceLabels(field);
	});
	return customFields;
}

function setFormservFieldNameHash(fields) {
	let formServFieldNameHash = {};
	let rcSetNameHash = (field) => {
		formServFieldNameHash[field.name] = field.formservFieldName;
		field.fields?.forEach(childField => rcSetNameHash(childField));
	}
	fields?.forEach(field => rcSetNameHash(field));

	return formServFieldNameHash;
}


/*---- SR Keyword "store" renaming in BR to match the SR Custom Field Rename */
function replaceKeywordsInBR(obj) {

	if(obj.srKeywordReplaced) return obj;

	let sanitizeName = (name) => {
		if (name.includes(KEYWORDS.BR_REPLACE_FROM_1)) {
			return name.replace(KEYWORDS.BR_REPLACE_FROM_1, KEYWORDS.BR_REPLACE_TO_1);
		}
		
		return name.replace(KEYWORDS.BR_REPLACE_FROM_2, KEYWORDS.BR_REPLACE_TO_2);
	}

	// Check and replace keywords in actions
	obj.action_data.action = obj.action_data.action?.map(action => {
		action.name = action.name?.map(sanitizeName)

		if(action.nested_levels) {
			action.nested_levels = action.nested_levels.map(sanitizeName);
		}
		return action;
	});

	// Check and replace keywords in condition
	// eslint-disable-next-line no-unused-vars
	for (let condType in obj.condition_data) {
		obj.condition_data[condType] = obj.condition_data[condType]?.map(condition => {
			condition.name = sanitizeName(condition.name);
			if(condition.placeholder) {
				condition.value = sanitizeName(condition.value);
			}
			return condition;
		});
	}

	obj.srKeywordReplaced = true;
	return obj;
}

/**
 * Extracts field name from property path for formula field callback registry.
 * Used by DynamicFormFor to lookup callbacks when a field value changes.
 * 
 * @param {string} propertyName - Full property path (e.g., 'customField.sr_text_field_1')
 * @returns {string} - Field name (e.g., 'sr_text_field_1')
 */
function getFieldNameFromProperty(propertyName) {
	return propertyName.includes('.') ? propertyName.split('.').pop() : propertyName;
}

function getFieldNameFromModel({fieldName, customFieldPrefix }) {
	return fieldName ? `${customFieldPrefix}${fieldName}` : null;
}

function getPlaceholderFieldName({fieldName, customFieldPrefix , fieldNamePrefix = KEYWORDS.PREFIX }) {
	return fieldName ? `${customFieldPrefix}${fieldNamePrefix}${fieldName}` : null;
}

/**
 * Triggers formula evaluations for fields after they've been updated.
 * Used for prepopulation, copy from parent, and clearing values scenarios.
 * 
 * @param {Array} fields - Array of field objects with { fieldName, value, [itemId] }
 * @param {Function} triggerFormulaEvaluations - The trigger function from parent component
 * @param {String|Number} itemId - Item ID to generate formId
 * @param {Boolean} isChildItem - Whether this is for a child item (affects property name format)
 */
function triggerFormulasForFields(fields, triggerFormulaEvaluations, itemId, isChildItem = false) {
	if (!fields || fields.length === 0 || !triggerFormulaEvaluations) {
		return;
	}

	const formId = `sr-form-${itemId}`;
	triggerFormulaEvaluations(fields, formId, isChildItem);
}

export {
	convertToHTML,
	addValidations,
	sanitizeValue,
	isDateField,
	getFlatFields,
	getUpdatedCustomFields,
	replaceKeywordsInBR,
	setFormservFieldNameHash,
	getFieldNameFromProperty,
	getFieldNameFromModel,
	getPlaceholderFieldName,
	triggerFormulasForFields
}
