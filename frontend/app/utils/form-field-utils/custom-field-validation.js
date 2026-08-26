import { computed } from '@ember/object';
import { validator } from 'ember-cp-validations';
import { camelize } from '@ember/string';
import { COMMON_FIELDS_VALIDATORS as VALIDATORS } from 'freshservice/constants/common/validator';
import { INPUT_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';
import { getFroalaEditorContent } from 'freshservice/utils/common';

/*
	This validation can be used for fields rendered with schema defined using the `custom-fields` model
	 - Backend with Formserv Gem and Frontend with Formserv Addon
*/
export default function populateCustomFieldValidations(fieldsSchema, { shouldIncludeCustomFieldInName = true, customFieldPrefix, defaultFieldPrefix }) {
	let validationJSON = {};

	fieldsSchema.forEach(field => {
		const shouldIncludeCustomFieldPrefix = defaultFieldPrefix ? field.custom : shouldIncludeCustomFieldInName;
		validationJSON = _addFormatValidation(validationJSON, field, shouldIncludeCustomFieldPrefix, false, customFieldPrefix, defaultFieldPrefix);
		if(field.fields?.length) {
			_buildDependentFieldValidation(field, validationJSON, { shouldIncludeCustomFieldInName, customFieldPrefix });
		}
	});

	return validationJSON;
}

function _getPrefixedCustomFieldName(customFieldPrefix, fieldName) {
	if(customFieldPrefix){
		return `${customFieldPrefix}.${fieldName}`;
	}
	return `customField.${fieldName}`;
}

function _getFieldName(field, defaultFieldPrefix) {
	if (defaultFieldPrefix && !field.custom) {
		return `${defaultFieldPrefix}.${camelize(field.name)}`;
	}
	return field.name;
}

/*
			Note: 
				With the default mandatory field validation, we are also adding type validations for
				 - Number field (Since we are using input type "text" to have consistency across browsers)
				 - Decimal field (Since we are using input type "text" to have consistency across browsers)
				 - Url field
				And adding max length validations
		*/
function _addFormatValidation(validationJSON, field, shouldIncludeCustomFieldInName, isDynamicField, customFieldPrefix, defaultFieldPrefix) {
	let key = shouldIncludeCustomFieldInName ? _getPrefixedCustomFieldName(customFieldPrefix, field.name) : _getFieldName(field, defaultFieldPrefix);
	let isRequired = field.required && !isDynamicField;

	// Skip all validations for formula fields - value comes from eval-serv
	if (field.fieldOptions?.formula === 'true') {
		return validationJSON;
	}

	const hasServerValidation = Boolean(field?.fieldOptions?.validation_type);
	switch (field.type) {
		// Decimal and Number fields
		case 1010:
			validationJSON[key] = [];
			isRequired && validationJSON[key].push(VALIDATORS['default']());
			validationJSON[key] = [
				...validationJSON[key],
				VALIDATORS['decimal-field'](!isRequired),
			];
			break;

		case 1004:
		case 1021:
			validationJSON[key] = [];
			isRequired && validationJSON[key].push(VALIDATORS['default']());
			validationJSON[key] = [
				...validationJSON[key],
				VALIDATORS['number-text-field'](!isRequired)
			];
			break;

		// URL Field
		case 1009:
			validationJSON[key] = [];
			isRequired && validationJSON[key].push(VALIDATORS['default']());
			validationJSON[key] = [
				...validationJSON[key],
				VALIDATORS['url-field'](!isRequired),
				VALIDATORS['default-length']()
			];
			break;

		// Text field
		case 1001:
			validationJSON[key] = [VALIDATORS['default-length']()];
			if (isRequired)
				validationJSON[key].push(VALIDATORS['default'](!isRequired))
			break;

		// Email field
		case 1012:
			validationJSON[key] = [];
			isRequired && validationJSON[key].push(VALIDATORS['default']());
			validationJSON[key] = [
				...validationJSON[key],
				VALIDATORS['email-field'](!isRequired, field)
			];
			break;

		// File field
		case 1014:
			validationJSON[key] = [];
			isRequired && validationJSON[key].push(VALIDATORS['default']());
			validationJSON[key] = [
				...validationJSON[key],
				VALIDATORS['file-field'](field)
			];
			break;

		// Rich text field
		case 1028:
			validationJSON[key] = [VALIDATORS['rich-text-field-length']()];
			isRequired && validationJSON[key].push(VALIDATORS['default'](field));
			break;

		default:
			if (isRequired) {
				validationJSON[key] = (VALIDATORS[field.inputType] && field.inputType !== 'textarea-field')
					? VALIDATORS[field.inputType](!field.required)
					: VALIDATORS['default']();
			}
	}

	// Normalize to array if validationJSON[key] is an object -  from above switch case default case where the validation is directly assigned as an object instead of an array
	// we can remove this once if validationJSON[key] is always an array from the switch case
	if(validationJSON[key] && !Array.isArray(validationJSON[key])) {
		validationJSON[key] = [validationJSON[key]];
	}

	if(hasServerValidation) {
		validationJSON[key] = validationJSON[key] || [];
		validationJSON[key] = [...validationJSON[key], VALIDATORS['server-errors']()];
	}

	return validationJSON;
}

// Recursive function for adding validation to nested fields and dynamic fields
function _buildDependentFieldValidation(parentField, validationJSON, options) {
	let { shouldIncludeCustomFieldInName, customFieldPrefix } = options;
	parentField.fields.forEach(field => {

		validationJSON = _addFormatValidation(validationJSON, field, shouldIncludeCustomFieldInName, true, customFieldPrefix);

		if(field.required) {
			let key = shouldIncludeCustomFieldInName ? _getPrefixedCustomFieldName(customFieldPrefix, field.name) : field.name;
			let parentFieldKey = shouldIncludeCustomFieldInName ? _getPrefixedCustomFieldName(customFieldPrefix, parentField.name) : parentField.name;
			if(validationJSON[key] === undefined) {
				validationJSON[key] = [];
			}
			validationJSON[key].push(validator('presence', {
				messageKey: 'fs.validation.required',
				presence: true,
				disabled: computed(`model.${parentFieldKey}`, function () {
					if (parentField.type === INPUT_TYPE_MAP.section)
						return false;

					if(shouldIncludeCustomFieldInName) {
						const customFields = customFieldPrefix ? this.model.get(customFieldPrefix) : this.model.customField;
						if (customFields) {	
							return !(_getDependentValues(customFields, field)).includes(customFields[parentField.name])
						}
						else {
							return true;
						}
					}
					else {
						return !(_getDependentValues(this.model, field)).includes(this.model[parentField.name])
					}
				}),
				value(model, attribute) {
					if (field?.fieldOptions?.richText) {
						let value = model.get(attribute);
						if (value) {
							return getFroalaEditorContent(value.toString());
						}
						return value;
					}
					return model.get(attribute);
				}
			}));
		}
		field.fields?.length && _buildDependentFieldValidation(field, validationJSON, options);
	});
}


function _getDependentValues(model, field) {
	// Logic for the last level field in the nested field, since the value is dependent on both parent fields
	if (field.isNestedChild && !field.isNestedParent && field.parent?.parent?.isNestedParent) {
		let topLevelValue = model.get(field.parent.parent.name);
		let topLevelChoice = field.parent.parent.getChoices.findBy('value', topLevelValue);
		if (!topLevelChoice) return [];

		// When setOptions in BR is executed, the choice will be a JSON object instead of class object
		let topLevelDependentIdKey = field.parent.parent.getChoices instanceof field.parent.parent.choices.constructor ? 'dependentIds' : 'dependent_ids';
		let secondLevelDependentIdKey = field.parent.getChoices instanceof field.parent.choices.constructor ? 'dependentIds' : 'dependent_ids';

		let secondLevelValue = model.get(field.parent.name);
		let secondLevelChoice = field.parent.getChoices.find(ch => ch.value === secondLevelValue && topLevelChoice[topLevelDependentIdKey].choice.includes(ch.id));
		if (!secondLevelChoice || !secondLevelChoice[secondLevelDependentIdKey].choice.length) return [];

		return [secondLevelChoice.value];
	}

	// For other Nested Fields and Section Fields
	return field.dependentValues;
}