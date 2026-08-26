import { HEALTH_STATUS_OPTIONS } from 'freshservice/constants/services/common';

const SERVICE_FILTER_FORM = (intl) => {
	return {
		name: 'filter-service-form',
		formOptions: { class: 'ember-form', reApplyValidations: true },
		fields: [
			{
				name: 'workspaceId',
				label: intl.t('fs.common.workspace'),
				choices: [],
				fieldOptions: {
					allowClear: false,
					optionsComponent: 'ui-components/dropdown/workspace/select-option',
					selectedItemComponent: 'ui-components/dropdown/workspace/selected-option'
				}
			},
			{
				name: 'assetTypeId',
				label: intl.t('fs.services.service_type')
			},
			{
				name: 'groupId',
				label: intl.t('fs.services.list.managed_by_grp'),
				choices: [],
			},
			{
				name: 'agentId',
				label: intl.t('fs.services.list.managed_by'),
				choices: [],
			},
			{
				name: 'createdAt',
				label: intl.t('fs.common.created'),
				placeholder: intl.t('fs.common.date.time_period'),
				allowNull: true
			},
			{
				name: 'updatedAt',
				label: intl.t('fs.common.updated'),
				placeholder: intl.t('fs.common.date.time_period'),
				allowNull: true
			}
		],
	};
};

const SERVICE_FILTER_ADDITIONAL_FIELDS = (intl) => {
	return [
		{
			name: 'health',
			label: intl.t('fs.services.list.status'),
			inputType: 'multi-select-dropdown-field',
			choices: HEALTH_STATUS_OPTIONS(intl),
		},
		{
			name: 'workspaceId'
		},
		{
			name: 'createdAt',
			choices: [
				{ id: 'today', label: intl.t('fs.common.date.today') },
				{ id: 'yesterday', label: intl.t('fs.common.date.yesterday') },
				{ id: 'this_week', label: intl.t('fs.common.date.this_week') },
				{ id: 'this_month', label: intl.t('fs.common.date.this_month') },
				{ id: 'two_months', label: intl.t('fs.common.date.last_two_months') },
				{ id: 'six_months', label: intl.t('fs.common.date.last_six_months') },
				{ id: 'created_at_time_period', label: intl.t('fs.common.date.time_period'),
					dependentIds: { field: ['createdAt_date_range'] } }
			],
		},
		{
			name: 'updatedAt',
			choices: [
				{ id: 'today', label: intl.t('fs.common.date.today') },
				{ id: 'yesterday', label: intl.t('fs.common.date.yesterday') },
				{ id: 'this_week', label: intl.t('fs.common.date.this_week') },
				{ id: 'this_month', label: intl.t('fs.common.date.this_month') },
				{ id: 'two_months', label: intl.t('fs.common.date.last_two_months') },
				{ id: 'six_months', label: intl.t('fs.common.date.last_six_months') },
				{ id: 'updated_at_time_period', label: intl.t('fs.common.date.time_period'),
					dependentIds: { field: ['updatedAt_date_range'] } }
			],
		},
	];
};

const SERVICE_FILTER_ALLOWED_FIELDS = [
	'workspaceId',
	'assetTypeId',
	'health',
	'impact',
	'groupId',
	'agentId',
	'createdAt',
	'updatedAt',
];

const SERVICE_FILTER_FIELDS_MAP = {
	workspaceId: 'power-select-field',
	assetTypeId: 'power-select-field',
	groupId: 'multi-select-dropdown-field',
	agentId: 'multi-select-dropdown-field',
	impact: 'multi-select-dropdown-field',
	health: 'multi-select-dropdown-field',
	createdAt: 'dependent-date-range-field',
	updatedAt: 'dependent-date-range-field',
};

const CONDITION_HASH_FOR_FILTER_FIELDS = {

	workspaceId: {
		condition: 'workspace_id',
		operator: 'is_in',
		type: 'default',
		dataType: 'int'
	},
	assetTypeId: {
		condition: 'asset_type_id',
		operator: 'is_in',
		type: 'default',
		dataType: 'int'
	},
	health: {
		condition: 'health',
		operator: 'is_in',
		type: 'default'
	},
	impact: {
		condition: 'impact',
		operator: 'is_in',
		type: 'default'
	},
	groupId: {
		condition: 'group_id',
		operator: 'is_in',
		type: 'default',
		dataType: 'int'
	},
	agentId: {
		condition: 'agent_id',
		operator: 'is_in',
		type: 'default',
		dataType: 'int'
	},
	createdAt: {
		condition: 'created_at',
		operator: 'is_greater_than',
		type: 'default'
	},
	updatedAt: {
		condition: 'updated_at',
		operator: 'is_greater_than',
		type: 'default'
	},
}

export {
	SERVICE_FILTER_FORM,
	SERVICE_FILTER_FIELDS_MAP,
	SERVICE_FILTER_ALLOWED_FIELDS,
	SERVICE_FILTER_ADDITIONAL_FIELDS,
	CONDITION_HASH_FOR_FILTER_FIELDS
};
