import ENV from 'freshservice/config/environment';
import { DEPARTMENT_URL } from 'freshservice/constants/common/edit-form';
import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';

const EDIT_FORM_FIELDS_KEYS = ['subject', 'requesterId', 'departmentId', 'description'];
const EDIT_FORM_FROALA_ID = 'edit-form-froala-editor';
const AGENT_URL = '/search/autocomplete/itil_agents';

const EDIT_PROBLEM_FORM_FIELDS = [
	{
		inputType: 'text-field',
		name: 'subject',
		label: 'fs.tickets.details.subject',
		editable: true,
		maxlength: 255,
		required: false,
		renderInPlace: true
	}, {
		inputType: 'auto-complete',
		name: 'requesterId',
		label: ENV.APP.mspEnabled ? 'fs.tickets.details.search_contact' : 'fs.tickets.details.search_requester',
		optionLabelPath: 'details',
		optionTargetPath: 'results',
		renderInPlace: true,
		disabled: false,
		editable: true,
		required: true,
		placeholder: 'fs.common.no_value',
		searchEnabled: true,
		fieldClasses:'requester-field',
		fieldOptions: {
			allowClear: false,
			creatable: false,
			allowRenderLikeSIC: false,
			minSearchCharLength: '2',
		},
		link: AGENT_URL
	}, {
		inputType: 'power-select-field',
		name: 'departmentId',
		link: DEPARTMENT_URL,
		label: ENV.APP.mspEnabled ? 'fs.tickets.details.company' : 'fs.tickets.details.department',
		optionValuePath: "id",
		optionLabelPath: "value",
		optionTargetPath: "results",
		renderInPlace: true,
		editable: true,
		disabled: false,
		required: false,
		placeholder: 'fs.common.no_value',
		fieldOptions: {
			creatable: false
		}
	}, {
		inputType: 'auto-complete',
		name: 'departmentId',
		link: DEPARTMENT_URL,
		label: ENV.APP.mspEnabled ? 'fs.tickets.details.company' : 'fs.tickets.details.department',
		optionValuePath: "",
		optionLabelPath: "value",
		optionTargetPath: "results",
		renderInPlace: true,
		editable: true,
		disabled: false,
		required: false,
		placeholder: 'fs.common.no_value',
		searchEnabled: true,
		fieldOptions: {
			allowRenderLikeSIC: false,
			creatable: false,
			minSearchCharLength:'2'
		}
	}, {
		inputType: 'textarea-field',
		name: 'description',
		label: 'fs.tickets.details.description',
		autocomplete: 'off',
		editable: true,
		required: false,
		fieldOptions: {
			...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
			id: EDIT_FORM_FROALA_ID,
			renderInPlace: true,
			hasCustomEvents: true,
			canShowBackButton: true,
			
			// For consistency with tickets (Bug fixes in copy paste actions in Froala)
			useDivOnEnter: true, 
			skipEmptyBR: true,
		}
	}
];

export {
	EDIT_FORM_FIELDS_KEYS,
	EDIT_PROBLEM_FORM_FIELDS,
	EDIT_FORM_FROALA_ID
};
