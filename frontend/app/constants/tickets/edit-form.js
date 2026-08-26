import ENV from 'freshservice/config/environment';
import { REQUESTER_URL, DEPARTMENT_URL } from 'freshservice/constants/common/edit-form';
import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/with-canned-response';

const EDIT_FORM_FIELDS_KEYS = ['subject', 'requesterId', 'departmentId', 'description'];
const EDIT_FORM_FROALA_ID = 'edit-form-froala-editor';

const REQUESTED_FOR_ID = 'requestedForId';

const EDIT_TICKET_FORM_FIELDS = [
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
			allowRenderLikeSIC: false,
			allowClear: false,
			creatable: false,
			minSearchCharLength: '2',
		},
		link: REQUESTER_URL
	}, {
		inputType: 'auto-complete',
		name: 'requestedForId',
		label: 'fs.tickets.details.requested_for',
		optionLabelPath: 'details',
		optionTargetPath: 'results',
		renderInPlace: true,
		disabled: false,
		editable: true,
		required: false,
		placeholder: 'fs.common.no_value',
		searchEnabled: true,
		fieldOptions: {
			allowRenderLikeSIC: false,
			allowClear: false,
			creatable: false,
			minSearchCharLength: '2'
		},
		link: REQUESTER_URL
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
			parseCannedResponsePlaceholders: true
		}
	}
];

export {
	EDIT_FORM_FIELDS_KEYS,
	EDIT_TICKET_FORM_FIELDS,
	EDIT_FORM_FROALA_ID,
	REQUESTED_FOR_ID
};
