import ENV from 'freshservice/config/environment';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { buildFBAutocompleteSchema } from 'freshservice/utils/form-field-utils/autocomplete-field-config';

const ADD_NEW_REQUESTER_FORM_SCHEMA_FIELDS = [
	{
		name: 'firstName',
		label: 'fs.common.user_fields.first_name',
		inputType: 'text-field',
		editable: true,
		required: true
	},
	{
		name: 'lastName',
		label: 'fs.common.user_fields.last_name',
		inputType: 'text-field',
		editable: true,
		required: false
	},
	{
		name: 'phone',
		label: 'fs.common.user_fields.work_phone',
		inputType: 'text-field',
		editable: true,
		required: false
	},
	{
		name: 'departmentId',
		label: ENV.APP.mspEnabled ? 'fs.common.department_msp' : 'fs.common.department',
		inputType: 'power-select-field',
		editable: true,
		allowNull: true,
		optionLabelPath: 'value',
		optionValuePath: 'id',
		renderInPlace: true,
		required: false,
		placeholder: 'fs.common.select',
		fieldClasses: 'department-field',
		searchEnabled: true,
		getChoices: []
	}
];

const BUILD_FORM_SCHEMA = function (fieldsMetaInfo, isFreshidV2Account, departmentField, isDepartmentSearchEnabled, shouldAppendWorkspaceField, preSelectedWorkspace) {
	const email = {
		name: 'primaryEmail',
		label: 'fs.common.user_fields.email',
		inputType: 'text-field',
		editable: true
	};

	const mobile = {
		name: 'mobile',
		label: 'fs.common.user_fields.mobile_phone',
		inputType: 'text-field',
		editable: true,
		required: false,
	};

	let schemaFields = deepCloneNestedObject(ADD_NEW_REQUESTER_FORM_SCHEMA_FIELDS); // Cloning is necessary as we are altering the the schema

	if (isFreshidV2Account) {

		// if account is in v2 show email field at the top and mobile phone field after work phone field.
		schemaFields.unshift(email);
		schemaFields.splice(4, 0, mobile);
	} else {

		// if account is in v0 show email field after last name and change the label of work phone field to phone number.
		schemaFields.splice(2, 0, email);
		schemaFields[3].label = 'fs.common.user_fields.phone_number';
	}


	if (shouldAppendWorkspaceField) {
		let field = {
			name: 'workspaceId',
			required: true,
			isWorkspaceField: true,
			label: 'fs.common.workspace',
			showLabel: true,
			editable: !preSelectedWorkspace,
			fieldOptions: {},
			additionalParams: {
				state: 'active',
			},
		};

		if (preSelectedWorkspace) field.fieldOptions.selectedOption = preSelectedWorkspace;
		const wsField = buildFBAutocompleteSchema({ field });
		schemaFields.unshift(wsField);
	}

	let deptSchema = schemaFields[schemaFields.length - 1];

	if (isDepartmentSearchEnabled) {
		schemaFields[schemaFields.length - 1] = {
			...deptSchema,
			inputType: 'auto-complete',
			required: fieldsMetaInfo.department_field_required, // from requesters meta api
			link: '/search/autocomplete/departments',
			optionValuePath: 'id',
			optionTargetPath: 'results',
			placeholder: 'fs.common.search',
			fieldOptions: {
				creatable: false,
				multiple: false,
				allowClear: true
			}
		}
	} else {
		deptSchema.required = fieldsMetaInfo.department_field_required; // from requesters meta api

		// setting choices to department field from the data we got from ticket form field.
		// converting id to string since our dynamic-form-for powerselect expects in string and unescaping special characters for department name
		deptSchema.getChoices = departmentField.choices.map((choice) => ({
			id: choice.id.toString(),
			value: choice.value,
		}));
	}

	return {
		formOptions: {
			class: 'ember-form'
		},
		fields: schemaFields
	};
};

export {
	BUILD_FORM_SCHEMA
};
