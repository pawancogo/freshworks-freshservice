import { A } from '@ember/array';
import { set } from '@ember/object';
import { camelize } from '@ember/string';
import { isPresent, isEmpty } from '@ember/utils';

import { parseFieldsRecursive } from 'freshservice/utils/form-field-utils/common';

const _getTopLevelNestedFields = (formSchemaFields, nestedFields = []) => {
	formSchemaFields.forEach(field => {
		if (field.isNestedField) {
			nestedFields.push(field);
		} else if (field.fields) {
			_getTopLevelNestedFields(field.fields, nestedFields);
		}
	});
	return nestedFields;
}

const _enableCamelize = (field, options) => {
	const { camelize, disableCamelizeForCustomFields } = options;
	return camelize &&
		!(disableCamelizeForCustomFields && (field.name.includes('customFields.') || field.custom));
}

const _validateEachField = (field, validationsJson, modelSchema, options, filteredIds) => {
	if (isEmpty(field)) {
		return;
	}

	let fieldName = _enableCamelize(field, options) ? camelize(field.name) : field.name;
	let fieldValue = modelSchema.get(fieldName);

	if (isEmpty(fieldValue)) {
		// No need to continue validating child fields as the current field is invalid
		return;
	}

	// field.getChoices will contain all the choices for all parent possible values
	// We need to remove the fields that are not related to parent selectec field choices
	let choices = isPresent(filteredIds) ? field.getChoices
		.filter(f => filteredIds.includes(f.id)) : field.getChoices

	const nestedFieldObj = A(choices).findBy('value', fieldValue);
	const dependentIds = nestedFieldObj?.dependentIds
	const selectedChoiceDependentIds = dependentIds?.choice;

	if (isEmpty(selectedChoiceDependentIds) && isPresent(field.fields)) {

		// If there are no dependent fields we need to remove validations for child fields as they wont be rendered in UI
		parseFieldsRecursive(field.fields, (invalidField) => {
			let fieldName = _enableCamelize(invalidField, options) ? camelize(invalidField.name) : invalidField.name;
			delete validationsJson[fieldName];
		});
	} else {
		_validateEachField(field.fields[0], validationsJson, modelSchema, options, selectedChoiceDependentIds);
	}
}

/**
 * @name processNestedFieldValidations
 * @public
 * @description Updates the given validationsJson by removing the nested field validations based on the selected choice
 * @param {JSON} validationsJson
 * @param {DS.Model} modelSchema
 * @param {[Object]} formSchemaFields
 * @param {Object} options - { camelize, disableCamelizeForCustomFields }
 *
 * @returns Object - Updated validationsJson
 */
const processNestedFieldValidations = (validationsJson, modelSchema, formSchemaFields, options) => {
	let topLevelNestedFields = _getTopLevelNestedFields(formSchemaFields);
	topLevelNestedFields.forEach(level1Field => _validateEachField(level1Field, validationsJson, modelSchema, options));
	return validationsJson;
}

// current level will be updated already, clear from next level
const traverseAndDelete = (model, property, field, found) => {
	if(!field) return;

	let name = field.defaultField ? camelize(field.name) : field.name;
	// clear sub levels if parent level is found
	if(found) set(model, name, null);
	// found the level
	if(name === property) found = true;

	traverseAndDelete(model, property, field.fields[0], found);
}

// Would handle TCPR property form in details page. 
// All fields other than nested field would be untouched in this method.
const handleNestedFieldUpdate = (model, property, formSchema) => {
	let topLevelNestedFields = _getTopLevelNestedFields(formSchema.fields);
	// return if no nested field available.
	if(topLevelNestedFields.length == 0) return;
	let parentField = topLevelNestedFields.filter((field) => {
		// return if field has no child fields
		if(!field.fields?.length) return false;
		let name = _getFieldName(field);
		// return true if parent field found.
		if(name === property) return true;
	})?.[0];

	if(parentField) {
		// If level0 is updated, below will be triggered.
		traverseAndDelete(model, property, parentField, false);
	}
	if(!parentField) {
		// If level1 or level2 is updated, below will be triggered.
		// matchedNestedField - will be always level 1 field if it got updated. traverseAndDelete needs to be triggered for level 1 only.
		// matchedNestedField will be undefined if the level 2 has been updated. In that case, we dont have to trigger traverseAndDelete
		let matchedNestedField = topLevelNestedFields.filter((field) => {
			// return if field has no child fields
			if(!field.fields?.length) return false;
			let name = _getFieldName(field.fields[0]);
			// return true if field found.
			if(name === property) return true;
		})?.[0];
		if(matchedNestedField) {
			traverseAndDelete(model, property, matchedNestedField.fields[0], false);
		}
	}
}

const _getFieldName = (field) => {
	return field.defaultField ? camelize(field.name) : field.name;
}

export { handleNestedFieldUpdate, processNestedFieldValidations }
