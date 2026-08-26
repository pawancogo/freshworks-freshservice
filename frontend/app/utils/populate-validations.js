import { computed } from '@ember/object';
import { camelize } from '@ember/string';
import { APPLICATION_FIELD_VALIDATORS } from 'freshservice/constants/purchase-orders/add-to-inventory';

const constructValidationJson = function (field, options, validationsJson) {
	
	// TODO: we need to generalize a way to identify the customField
	const enableCamelize = options.camelize &&
		!(options.disableCamelizeForCustomFields &&
			(field.name.includes('customFields.') || field.custom)); // If custom fields are of type fragment we dont need to camelize
	
	let key = '';
	key = field.name;
	key = field.custom ? `customField.${key}` : key; //camelize(key);
	key = enableCamelize ? camelize(key) : key; // camelize will be set to true for model based flows, not json based
	
	// TODO: Since this is a generic file, `APPLICATION_FIELD_VALIDATORS` has to come from the caller
	let validatorDefined = APPLICATION_FIELD_VALIDATORS;

	if(options.customValidator) {
		validatorDefined = options.customValidator;
	}

	if (!field.hidden) {	 // hidden fields can be skipped from validations
		if (field.required) { 
			
		
			let validationType = (field.inputType === 'checkbox-field')
				? validatorDefined['checkbox-field']()
				: validatorDefined['default'](field);
		
			//field.disabled is used to disable/enable field cp validation
			// based on ${ field.name } _validate property in the model
			if (field.disabled) {
				validationType.options.disabled = computed.not(
					`model.${field.name}_validate`
				);
			}

			validationsJson[key] = validationType;
		}

		if (field.inputType !== 'checkbox-field') {
			additionalValidationsForFields(field, validatorDefined, key, validationsJson, options);
		}
	}

	// This recursive will construct both nested fields (field.fields.length === 1)
	// and section fields (field.fields.length > 1) validations.
	if (field.fields && field.fields.length > 0 && field.getChoices && field.getChoices.length > 0) {
		populateValidations(field.fields, options, validationsJson);
	}
	
	if(field.inputType == 'render-component' ){
		populateValidations(field.fields, options, validationsJson);
	}
};

const additionalValidationsForFields = (field, validatorDefined, key, validationsJson, options) => {
	let inputType = field.inputType
	let fieldValidation = validatorDefined[inputType]?.(field);
	if(fieldValidation || (field.inputType === 'text-field' && (field.isNumberField || field.isDecimalField))) {
		let validationsArray = validationsJson[key] ? [validationsJson[key]] : [];
		
		if (fieldValidation) validationsArray.push(fieldValidation);

		if (field.inputType === 'text-field' && (field.isNumberField || field.isDecimalField)) {
			let { gte, lte, integer } = options?.validationOptions?.numberField || {};
			let validation = field.isNumberField ?
				validatorDefined['number-field'](!field.required, gte, lte, integer) :
				validatorDefined['decimal-field'](!field.required);
			validationsArray.push(validation);
		}
		validationsJson[key] = validationsArray;
	}
};

// TODO: Have removed the camelize() for key
const populateValidations = function (fields, options = {}, validationsJson = {}) {

	if (fields && fields.length > 0) {
		fields.forEach((field) => {
			constructValidationJson(field, options, validationsJson);
		});
	}

	return validationsJson;
};

export default populateValidations;
