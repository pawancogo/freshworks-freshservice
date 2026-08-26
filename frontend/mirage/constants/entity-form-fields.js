import { deepCloneNestedObject } from 'freshservice/utils/common';

const WS_FIELD = { name: 'workspace_id', label: 'Workspace', field_type: 'default_workspace', required: false, required_for_closure: false, default_field: true, workspace_id: 1, traits: ['withChoiceTrait'] };

const GLOBAL_DEFAULT_FIELDS = [
	{ name: 'requester', label: 'Requester', field_type: 'default_requester', required: false, required_for_closure: false, default_field: true, workspace_id: 1, traits: ['withChoiceTrait'] },
	{ name: 'subject', label: 'Subject', field_type: 'default_subject', required: false, required_for_closure: false, default_field: true, workspace_id: 1 },
	{ name: 'description', label: 'Description', field_type: 'default_description', required: false, required_for_closure: false, default_field: true, workspace_id: 1 },
	{ name: 'planned_start_date', label: 'Planned Start Date', field_type: 'default_planned_start_date', required: false, required_for_closure: false, default_field: true, workspace_id: 1 },
	{ name: 'planned_end_date', label: 'Planned End Date', field_type: 'default_planned_end_date', required: false, required_for_closure: false, default_field: true, workspace_id: 1 },
	{ name: 'status', label: 'Status', field_type: 'default_status', required: false, required_for_closure: false, default_field: true, workspace_id: 1, traits: ['withChoiceTrait'] },
	{ name: 'priority', label: 'Priority', field_type: 'default_priority', required: false, required_for_closure: false, default_field: true, workspace_id: 1, traits: ['withChoiceTrait'] },
	{ name: 'group', label: 'Group', field_type: 'default_group', required: false, required_for_closure: false, default_field: true, workspace_id: 1 },
	{ name: 'agent', label: 'Agent', field_type: 'default_agent', required: false, required_for_closure: false, default_field: true, workspace_id: 1 },
	{ name: 'department', label: 'Department', field_type: 'default_department', required: false, required_for_closure: false, default_field: true, workspace_id: 1, traits: ['withChoiceTrait'] },
	{ name: 'category', label: 'Category', field_type: 'default_category', required: false, required_for_closure: false, default_field: true, workspace_id: 1, traits: ['withNestedChoiceTrait', 'withNestedFieldTrait'] }
];

const GLOBAL_CUSTOM_FIELDS = [
	{ name: 'custom_text', label: 'Custom Text - WS1', field_type: 'custom_text', required: false, required_for_closure: false, workspace_id: 1 },
	{ name: 'custom_paragraph', label: 'Custom Paragraph - WS1', field_type: 'custom_paragraph', required: false, required_for_closure: false, workspace_id: 1 },
	{ name: 'custom_checkbox', label: 'Custom Checkbox - WS1', field_type: 'custom_checkbox', required: false, required_for_closure: false, workspace_id: 1 },
	{ name: 'custom_number', label: 'Custom Number - WS1', field_type: 'custom_number', required: false, required_for_closure: false, workspace_id: 1 },
	{ name: 'custom_dropdown', label: 'Custom Dropdown - WS1', field_type: 'custom_dropdown', required: false, required_for_closure: false, workspace_id: 1, traits: ['withChoiceTrait'] },
	{ name: 'custom_date', label: 'Custom Date - WS1', field_type: 'custom_date', required: false, required_for_closure: false, workspace_id: 1 },
	{ name: 'custom_decimal', label: 'Custom Decimal - WS1', field_type: 'custom_decimal', required: false, required_for_closure: false, workspace_id: 1 },
	{ name: 'nested_field', label: 'Custom Nested Field - WS1', field_type: 'nested_field', required: false, required_for_closure: false, workspace_id: 1, traits: ['withNestedChoiceTrait', 'withNestedFieldTrait'] }
];

const GLOBAL_CUSTOM_FIELDS_FOR_CHANGE = [
	{ name: 'cfp_custom_planning_field_1', label: 'Custom Planning Field I - WS1', field_type: 'planning_field', required: false, required_for_closure: false, workspace_id: 1 },
	{ name: 'cfp_custom_planning_field_2', label: 'Custom Planning Field II - WS1', field_type: 'planning_field', required: false, required_for_closure: false, workspace_id: 1 }
];

const WORKSPACE_CUSTOM_FIELDS = {
	2: [
		{ name: 'ws_custom_text_2', label: 'Custom Text - WS2', field_type: 'custom_text', required: false, required_for_closure: false, workspace_id: 2 },
		{ name: 'ws_custom_paragraph_2', label: 'Custom Paragraph - WS2', field_type: 'custom_paragraph', required: false, required_for_closure: false, workspace_id: 2 },
		{ name: 'ws_custom_checkbox_2', label: 'Custom Checkbox - WS2', field_type: 'custom_checkbox', required: false, required_for_closure: false, workspace_id: 2 },
		{ name: 'ws_custom_number_2', label: 'Custom Number - WS2', field_type: 'custom_number', required: false, required_for_closure: false, workspace_id: 2 },
		{ name: 'ws_custom_dropdown_2', label: 'Custom Dropdown - WS2', field_type: 'custom_dropdown', required: false, required_for_closure: false, workspace_id: 2, traits: ['withChoiceTrait'] },
		{ name: 'ws_custom_date_2', label: 'Custom Date - WS2', field_type: 'custom_date', required: false, required_for_closure: false, workspace_id: 2 },
		{ name: 'ws_custom_decimal_2', label: 'Custom Decimal - WS2', field_type: 'custom_decimal', required: false, required_for_closure: false, workspace_id: 2 },
		{ name: 'ws_nested_field_2', label: 'Custom Nested Field - WS2', field_type: 'nested_field', required: false, required_for_closure: false, workspace_id: 2, traits: ['withNestedChoiceTrait', 'withNestedFieldTrait'] }
	],
	3: [
		{ name: 'ws_custom_text_3', label: 'Custom Text - WS3', field_type: 'custom_text', required: false, required_for_closure: false, workspace_id: 3 },
		{ name: 'ws_custom_paragraph_3', label: 'Custom Paragraph - WS3', field_type: 'custom_paragraph', required: false, required_for_closure: false, workspace_id: 3 },
		{ name: 'ws_custom_checkbox_3', label: 'Custom Checkbox - WS3', field_type: 'custom_checkbox', required: false, required_for_closure: false, workspace_id: 3 },
		{ name: 'ws_custom_number_3', label: 'Custom Number - WS3', field_type: 'custom_number', required: false, required_for_closure: false, workspace_id: 3 },
		{ name: 'ws_custom_dropdown_3', label: 'Custom Dropdown - WS3', field_type: 'custom_dropdown', required: false, required_for_closure: false, workspace_id: 3, traits: ['withChoiceTrait'] },
		{ name: 'ws_custom_date_3', label: 'Custom Date - WS3', field_type: 'custom_date', required: false, required_for_closure: false, workspace_id: 3 },
		{ name: 'ws_custom_decimal_3', label: 'Custom Decimal - WS3', field_type: 'custom_decimal', required: false, required_for_closure: false, workspace_id: 3 },
		{ name: 'ws_nested_field_3', label: 'Custom Nested Field - WS3', field_type: 'nested_field', required: false, required_for_closure: false, workspace_id: 3, traits: ['withNestedChoiceTrait', 'withNestedFieldTrait'] }
	]
};

const MODULE_FIELDS = {
	ticket: [],
	change: [
		{ name: 'impact', label: 'Impact', field_type: 'default_impact', required: false, required_for_closure: false, workspace_id: 1, default_field: true, traits: ['withChoiceTrait'] },
		{ name: 'risk', label: 'Risk', field_type: 'default_risk', required: false, required_for_closure: false, workspace_id: 1, default_field: true, traits: ['withChoiceTrait'] },
		{ name: 'change_type', label: 'Change Type', field_type: 'default_change_type', required: false, required_for_closure: false, workspace_id: 1, default_field: true, traits: ['withChoiceTrait'] },
		{ name: 'change_window', label: 'Maintenance Window', field_type: 'default_change_window', required: false, required_for_closure: false, workspace_id: 1, default_field: true },
		{ name: 'change_reason', label: 'Reason for Change', field_type: 'default_change_reason', required: false, required_for_closure: false, workspace_id: 1, default_field: true },
		{ name: 'change_impact', label: 'Impact', field_type: 'default_change_impact', required: false, required_for_closure: false, workspace_id: 1, default_field: true },
		{ name: 'change_plan', label: 'Rollout Plan', field_type: 'default_change_plan', required: false, required_for_closure: false, workspace_id: 1, default_field: true },
		{ name: 'backout_plan', label: 'Backout Plan', field_type: 'default_backout_plan', required: false, required_for_closure: false, workspace_id: 1, default_field: true },
	],
	problem: [
		{ name: 'impact', label: 'Impact', field_type: 'default_impact', required: false, required_for_closure: false, workspace_id: 1, default_field: true, traits: ['withChoiceTrait'] },
		{ name: 'due_by', label: 'Due by', field_type: 'default_due_by', required: false, required_for_closure: false, workspace_id: 1, default_field: true }
	],
	release: [
		{ name: 'release_type', field_type: 'default_release_type', required: false, required_for_closure: false, workspace_id: 1, default_field: true, traits: ['withChoiceTrait'] }
	]
};

const BASE_DEFAULT_FIELD_CHOICES = {
	requester: [
		{ active: true, is_agent: false, name: 'Test-1', primary_email: 'test-1@freshservice.com' },
		{ active: true, is_agent: false, name: 'Test-2', primary_email: 'test-2@freshservice.com' },
	],
	workspace_id: [
		{ id: 2, name: 'IT'},
		{ id: 3, name: 'HR'},
		{ id: 4, name: 'Sales'}
	],
	impact: [
		{ id: 1, value: 'Low' },
		{ id: 2, value: 'Medium' },
		{ id: 3, value: 'High' }
	],
	risk: [
		{ id: 1, value: 'Low' },
		{ id: 2, value: 'Medium' },
		{ id: 3, value: 'High' },
		{ id: 3, value: 'Very High' }
	],
	priority: [
		{ id: 1, value: 'Low' },
		{ id: 2, value: 'Medium' },
		{ id: 3, value: 'High' },
		{ id: 4, value: 'Urgent' }
	],
	department: [
		{ id: 1, value: 'Customer Support' },
		{ id: 2, value: 'Development' },
		{ id: 3, value: 'Finance' },
		{ id: 4, value: 'HR' },
		{ id: 5, value: 'IT' },
		{ id: 6, value: 'Operations' },
		{ id: 7, value: 'Sales' }
	],
	category: [1, 1, 'Hardware', 'Hardware', [2, 2, 'Computer', 'Computer', [2, 2, 'Mac', 'Mac', []]]]
}

const CHANGE_TYPE_CHOICES = [
	{ id: 1, value: 'Minor', visible: true },
	{ id: 2, value: 'Standard', visible: true },
	{ id: 3, value: 'Major', visible: true },
	{ id: 4, value: 'Emergency', visible: true },
	{ id: 5, value: 'Retrospective', visible: false },
	{ id: 6, value: 'Significant', visible: false },
	{ id: 7, value: 'Pre-approved', visible: false },
	{ id: 8, value: 'Normal', visible: false }
];

const BASE_DEFAULT_FIELD_CHOICES_BY_MODULE = {
	ticket: {
		...BASE_DEFAULT_FIELD_CHOICES
	},
	change: {
		...BASE_DEFAULT_FIELD_CHOICES,
		change_type: CHANGE_TYPE_CHOICES,
		status: [
			{ id: 1, value: 'Open' },
			{ id: 2, value: 'Planning' },
			{ id: 3, value: 'Awaiting Approval' },
			{ id: 4, value: 'Pending Release' },
			{ id: 5, value: 'Pending Review' },
			{ id: 6, value: 'Closed' }
		]
	},
	problem: {
		...BASE_DEFAULT_FIELD_CHOICES,
		status: [
			{ id: 1, value: 'Open' },
			{ id: 2, value: 'Change Requested' },
			{ id: 3, value: 'Closed' }
		]
	},
	release: {
		...BASE_DEFAULT_FIELD_CHOICES,
		status: [
			{ id: 1, value: 'Open' },
			{ id: 2, value: 'On Hold' },
			{ id: 3, value: 'In Progress' },
			{ id: 4, value: 'Incomplete' },
			{ id: 5, value: 'Completed' }
		],
		release_type: [
			{ id: 1, value: 'Minor' },
			{ id: 2, value: 'Standard' },
			{ id: 3, value: 'Major' },
			{ id: 4, value: 'Emergency' }
		]
	}
}

const BASE_FIELDS_BY_MODULE = ({ module, config }) => {
	let fields = config?.isSingleWorkspace ? [] :[WS_FIELD];
	let skipFields = config?.skipFields || [];

	fields.push(...GLOBAL_DEFAULT_FIELDS.filter(f => !skipFields.includes(f.name)));

	if (MODULE_FIELDS[module].length) fields.push(...MODULE_FIELDS[module]);

	// add all custom fields
	if(config.renderCustomFields) {
		fields.push(...GLOBAL_CUSTOM_FIELDS.filter(f => !skipFields.includes(f.name)));
		if(module === 'change') fields.push(...GLOBAL_CUSTOM_FIELDS_FOR_CHANGE);
	}

	// add additional custom fields
	if(config.additionalCustomFields?.length) fields.push(...config.additionalCustomFields);

	// add workspace fields
	if(config.renderWorkspaceFields && (config.multiWorkspace || config.workspaceId)) {
		if(config.multiWorkspace) {
			fields.push(...WORKSPACE_CUSTOM_FIELDS[2].filter(f => !skipFields.includes(f.name)), ...WORKSPACE_CUSTOM_FIELDS[3].filter(f => !skipFields.includes(f.name)));
		} else {
			fields.push(...WORKSPACE_CUSTOM_FIELDS[config.workspaceId].filter(f => !skipFields.includes(f.name)));
		}
	}
	// add additional workspace fields
	if(config.additionalWorkSpaceFields?.length) fields.push(...config.additionalWorkSpaceFields);

	return fields;
}

function generateFormFieldsConfigForModule({ module, config }) {
	let FIELD_LIST = BASE_FIELDS_BY_MODULE({ module, config });

	return FIELD_LIST.map((field) => {
		let defaultChoices = BASE_DEFAULT_FIELD_CHOICES_BY_MODULE[module][field.name] || [];
		let extraChoices = config?.overrideFieldConfig?.[field.name]?.choices || [];
		let overrideFieldConfig = config?.overrideFieldConfig?.[field.name] || {};
		let overrideFieldConfigTraits = overrideFieldConfig?.traits || [];
		let traits = field?.traits || [];

		delete overrideFieldConfig?.traits;

		return {
			...field,
			traits: [...traits, ...overrideFieldConfigTraits],
			...overrideFieldConfig,
			customChoices: [...defaultChoices, ...extraChoices]
		};
	});
}

function populateFormFieldsConfigForModule({ module, server, config = {} }) {
	let fields = deepCloneNestedObject(generateFormFieldsConfigForModule({ module, config }));

	fields.forEach((field) => {
		let traits = field?.traits || [];

		server.create(`${module}-form-field`, field, ...traits);
	});
}

export default {
	generateFormFieldsConfigForModule,
	populateFormFieldsConfigForModule
}
