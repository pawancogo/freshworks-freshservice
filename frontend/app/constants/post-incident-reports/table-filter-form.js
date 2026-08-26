import { DATE_CHOICES } from '../module-view';

const _FILTER_OPTIONS_STATUS = [
	{
		id: '1',
		value: 'fs.tickets.post_incident_report.state.draft',
	},
	{
		id: '2',
		value: 'fs.tickets.post_incident_report.state.published',
	},
];

const _FILTER_OPTIONS_APPROVAL_STATUS = [
	{
		id: '0',
		value: 'fs.common.approval.status.approval_requested',
	},
	{
		id: '1',
		value: 'fs.common.approval.status.approved',
	},
	{
		id: '2',
		value: 'fs.common.approval.status.rejected',
	},
	{
		id: '3',
		value: 'fs.common.approval.status.cancelled_default',
	},
	{
		id: '4',
		value: 'fs.common.approval.status.not_requested',
	},
];

const PIR_FILTER_FORM = {
	name: 'pir-filter-form',
	formOptions: { class: 'ember-form', reApplyValidations: true },
	fields: [
		{
			position: 1,
			name: 'workspace_id',
			fieldName: 'workspace_id',
			label: 'fs.common.workspace',
			inputType: 'power-select-field',
			defaultField: true,
			choices: [],
			optionLabelPath: 'name',
			optionValuePath: 'id',
			allowNull: false,
			fieldOptions: {
				allowClear: false,
				optionsComponent: 'ui-components/dropdown/workspace/select-option',
				selectedItemComponent:
					'ui-components/dropdown/workspace/selected-option',
			},
		},
		{
			position: 2,
			name: 'state',
			fieldName: 'state',
			label: 'fs.common.status',
			inputType: 'checkbox-group',
			defaultField: true,
			choices: _FILTER_OPTIONS_STATUS,
		},
		{
			position: 3,
			name: 'approval_status',
			fieldName: 'approval_status',
			label: 'fs.tickets.post_incident_report.approval_status',
			inputType: 'checkbox-group',
			defaultField: true,
			choices: _FILTER_OPTIONS_APPROVAL_STATUS,
		},
		{
			position: 4,
			name: 'updated_by',
			label: 'fs.common.created_by',
			choices: [{ id: 0, value: 'fs.common.me', deleted: false }],
			inputType: 'multi-select-dropdown-field',
			renderInPlace: true,
			defaultField: true,
		},
		{
			position: 5,
			name: 'created_at',
			fieldName: 'created_at',
			label: 'fs.post_incident_report.filter_fields.created_at',
			inputType: 'dependent-date-range-field',
			defaultField: true,
			fieldOptions: {
				allowClear: true,
			},
			choices: DATE_CHOICES,
		},
		{
			position: 6,
			name: 'impacted_services',
			label: 'fs.post_incident_report.filter_fields.impacted_services',
			link: '/api/_/services',
			inputType: 'auto-complete',
			allowNull: true,
			optionTargetPath: 'services',
			optionLabelPath: 'value',
			defaultField: true,
			fieldOptions: {
				multiple: true,
				allowClear: true,
				optionQueryPath: 'search',
				getModifiedOptions: (choices) =>
					choices.map(({ display_id, name }) => ({
						id: display_id + '',
						value: name,
					})),
			},
		},
	],
};
export { PIR_FILTER_FORM };
