/* eslint-disable no-console */
import { set } from '@ember/object';
import { A } from '@ember/array';
import { isEmpty } from '@ember/utils';
import { convertChoiceIdToString } from 'freshservice/utils/common';

const hasSections = (f) =>
	f.sections?.length > 0;

const getSectionParentFields = (moduleFormFields) =>
	moduleFormFields.filter(
		(f) => f.fieldType === 'custom_dropdown' && hasSections(f)
	);

const getFieldName = (name, removePrefix, prefix) => {
	return removePrefix ? name.replace(prefix, '') : name;
}

/**
 * @name processSectionFields
 * @public
 * @description Updates the given model schema with only parent + related children field values
 * 	and, resets all other values, to be invoked during form save, just before validations.
 * @param {DS.Model} modelSchema
 * @param {[FormFieldModel]} moduleFormFields
 * @param {[FormFieldModel]} secParentFields - Section parent fields
 * @param {Object} options
 *
 * @returns Array - Invalid section field names
 */
const processSectionFields = (modelSchema, moduleFormFields, secParentFields, options = { removePrefix: true, prefix: 'cf_' }) => {
	let invalidSectionFields = [];

	secParentFields.forEach((secParentField) => {
		let choiceIds = [];
		const value = modelSchema.customFields[getFieldName(secParentField.name, options.removePrefix, options.prefix)];

		if (value) {
			const choice = A(secParentField.choices).findBy('value', value);
			if(choice) {
				choiceIds.push(choice.id);
			}
		} else {
			// field reset had happened
			choiceIds = A([]);
		}

		let getInvalidFieldIds = () => {
			let validIds = [], invalidFieldIds = [];
			secParentField.sections.forEach(section => {
				const isInCurrentChoice = section.choice_ids.some((cId) => choiceIds.includes(cId));

				isInCurrentChoice ? validIds.push(...section.ticket_field_ids): invalidFieldIds.push(...section.ticket_field_ids);
			});
	
			invalidFieldIds = invalidFieldIds.filter(id => !validIds.includes(id));

			return invalidFieldIds;
		}

		const invalidFieldIds = getInvalidFieldIds();


		const invalidFieldNames = [];
		const isInvalid = (f) => {
			if (invalidFieldIds.includes(+f.id) && f.fieldType !== 'custom_content') {
				invalidFieldNames.push(getFieldName(f.name, options.removePrefix, options.prefix));
				if (f.fieldType === 'nested_field') {
					invalidFieldNames.push(...f.nestedFields.map((nestedField) => getFieldName(nestedField.name, options.removePrefix, options.prefix)));
				}
			}
		};
		moduleFormFields.forEach(isInvalid);
		// const invalidFieldNames = moduleFormFields.filter(isInvalid).map((f) => getFieldName(f.name, options.removePrefix, options.prefix));

		invalidSectionFields.push(...invalidFieldNames);

		// Update modelSchema
		// TODO: Should revisit setting invalid field names to null
		invalidFieldNames.forEach((invalidFieldName) => {
			set(modelSchema.customFields, invalidFieldName, null);
		});
	});
	return invalidSectionFields;
};

/**
 * @name processSectionFieldsValidation
 * @public
 * @description Updates the given `validationsJson` with necessary s.f validations only, and clears off the rest
 * @param {Object} validationsJson
 * @param {DS.Model} modelSchema
 * @param {[FormFieldModel]} moduleFormFields
 * @param {Object} options
 * @returns Object - updated `validationsJson` object
 *
 * @example Usage usage in component that handles section fields -
 * 		...
 * 		let validationsJson = populateValidations(this.formSchema.fields);
 * 		validationsJson = processSectionFieldsValidation(validationsJson, this.modelSchema, this.moduleFieldsService.ticketFormFields);
 *		...
 */
const processSectionFieldsValidation = (validationsJson, modelSchema, moduleFormFields, options = { removePrefix: true, prefix: 'cf_' }) => {
	let optionalSecParentChildFieldNames = [];
	let secParentFields = getSectionParentFields(moduleFormFields);

	let invalidSectionFields = processSectionFields(
		modelSchema,
		moduleFormFields,
		secParentFields
	);

	let optionalEmptySecParentFields = secParentFields.filter(
		(f) => !f.requiredForAgents && isEmpty(modelSchema.customFields[getFieldName(f.name, options.removePrefix, options.prefix)])
	);

	optionalEmptySecParentFields.forEach(({ sections }) => {
		let childIds = [].concat.apply([], A(sections).mapBy('ticket_field_ids'));

		let childNames = childIds.map(
			(id) => {
				let field = A(moduleFormFields).findBy('id', String(id));
				let fieldName = getFieldName(field.name, options.removePrefix, options.prefix);

				if (field.fieldType === 'nested_field') {
					return [fieldName, ...field.nestedFields.map((f) => getFieldName(f.name, options.removePrefix, options.prefix))];
				} else {
					return fieldName;
				}
			}
		);
		childNames = [].concat(...childNames);
		optionalSecParentChildFieldNames.push(...childNames);
	});

	const customFieldsPrefix = 'customFields.';

	Object.keys(validationsJson).forEach((validatingFieldName) => {

		validatingFieldName = validatingFieldName.replace(customFieldsPrefix, '');
		// 1. clear off child validations, when any parent sec field dd value is not set and not a mandatory field
		if (optionalSecParentChildFieldNames.includes(validatingFieldName)) {
			delete validationsJson[`${customFieldsPrefix}${validatingFieldName}`];
		}

		// 2. clear off validations for invalid child fields inside sec parent fields
		let invalids = invalidSectionFields;
		const index = invalids.indexOf(validatingFieldName);

		if (index > -1) {
			delete validationsJson[`${customFieldsPrefix}${validatingFieldName}`];
		}

	});
	return {invalidSectionFields, validationsJson};
};

const resetSectionChildFields = (parent, choice, modelSchema) => {
	if (choice?.dependentIds) {
		let childFieldIds = choice.dependentIds.field;
		childFieldIds.forEach(childFieldId => {
			let childField = A(parent.fields).findBy('id', childFieldId);
			childField && set(modelSchema, childField.name, null);
		});
	}
}

const buildSectionFieldChoices = (formField) => {
	let choices = convertChoiceIdToString(formField);

	choices.forEach((choice) => {
		let choiceSection = formField.sections.find((s) =>
			s.choice_ids.includes(+choice.id)
		);

		if (choiceSection) {
			choice.dependentIds = {
				field: choiceSection?.ticket_field_ids
					? [...choiceSection.ticket_field_ids.map((i) => i.toString())]
					: [],
			};
		}
	});
	return choices;
};

export { processSectionFields, processSectionFieldsValidation, resetSectionChildFields, buildSectionFieldChoices };
