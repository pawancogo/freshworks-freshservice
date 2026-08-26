const _FILTER_DATE_OPTIONS = [
	{ id: 'today', label: 'fs.common.date.today' },
	{ id: 'yesterday', label: 'fs.common.date.yesterday' },
	{ id: 'last_24_hours', label: 'fs.common.date.last_24_hours' },

	{ id: 'this_week', label: 'fs.common.date.this_week' },
	{ id: 'last_week', label: 'fs.common.date.last_week' },
	{ id: 'last_7_days', label: 'fs.common.date.last_7_days' },

	{ id: 'this_month', label: 'fs.common.date.this_month' },
	{ id: 'last_month', label: 'fs.common.date.last_month' },
	{ id: 'last_30_days', label: 'fs.common.date.last_30_days' },

	{ id: 'two_months', label: 'fs.common.date.last_two_months' },
	{ id: 'six_months', label: 'fs.common.date.last_six_months' },
];

const CREATED_AT_DATE_RANGE = [{ id: 'occurrence_time_time_period', label: 'fs.common.date.time_period', dependentIds: { field: ['occurrence_time_date_range'] } }];
const UPDATED_AT_DATE_RANGE = [{ id: 'updated_at_time_period', label: 'fs.common.date.time_period', dependentIds: { field: ['updated_at_date_range'] } }];

const _FILTER_OPTIONS_SEVERITY = [
	{ id: 'ok', value: 'ok' },
	{ id: 'warning', value: 'warning' },
	{ id: 'error', value: 'error' },
	{ id: 'critical', value: 'critical' },
];

// Status fields must be translated
const _FILTER_OPTIONS_STATUS = [
	{ id: 'open', value: 'fs.common.open' },
	{ id: 'reopen', value: 'fs.common.reopen' },
	{ id: 'resolved', value: 'fs.common.resolved' },
];

// Status fields must be translated
const _FILTER_OPTIONS_ASSOCIATION_STATUS = [
	{ id: '[]', value: 'fs.ams.list.associated' },
	{ id: 'null', value: 'fs.ams.list.unassociated' },
];

const _ALERT_FILTER_FORM_BASE = {
	name: 'alert-filter-form',
	formOptions: { class: 'ember-form', reApplyValidations: true },
};

const _ALERT_FILTER_FIELDS_COMMON = [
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
			selectedItemComponent: 'ui-components/dropdown/workspace/selected-option'
		}
	},
	{
		position: 2,
		name: 'occurrence_time',
		fieldName: 'occurrence_time',
		label: 'fs.ams.list.created_at',
		inputType: 'dependent-date-range-field',
		defaultField: true,
		fieldOptions: {
			allowClear: true
		},
		choices: [..._FILTER_DATE_OPTIONS, ...CREATED_AT_DATE_RANGE]
	},
	{
		position: 3,
		name: 'updated_at',
		fieldName: 'updated_at',
		label: 'fs.ams.list.updated_at',
		inputType: 'dependent-date-range-field',
		defaultField: true,
		fieldOptions: {
			allowClear: true
		},
		choices: [..._FILTER_DATE_OPTIONS, ...UPDATED_AT_DATE_RANGE]
	},
	{
		position: 5,
		name: 'severity',
		label: 'fs.ams.list.severity',
		inputType: 'multi-select-dropdown-field',
		choices: _FILTER_OPTIONS_SEVERITY,
		defaultField: true,
		fieldOptions: {
			multiple: true,
			allowClear: true,
		},
	},
	{
		position: 6,
		name: 'tags',
		label: 'fs.ams.list.tags',
		optionTargetPath: 'results',
		optionLabelPath: 'value',
		link: '/api/_/ams/search/suggest/tags?context=tags',
		inputType: 'auto-complete',
		defaultField: true,
		allowNull: true,
		fieldOptions: {
			multiple: true,
			allowClear: true,
			optionQueryPath: 'term',
			getModifiedOptions: (choices) => choices.map(tag => ({ value: tag }))
		},
	},
	{
		position: 7,
		name: 'status',
		label: 'fs.ams.list.status',
		inputType: 'multi-select-dropdown-field',
		choices: _FILTER_OPTIONS_STATUS,
		allowNull: true,
		defaultField: true,
		fieldOptions: {
			multiple: true,
			allowClear: true,
		},
	},
	{
		position: 8,
		name: 'integration_id',
		label: 'fs.ams.list.integration',
		inputType: 'auto-complete',
		optionTargetPath: 'integrations',
		optionLabelPath: 'value',
		link: '/api/_/ams/integrations/autocomplete',
		allowNull: true,
		defaultField: true,
		fieldOptions: {
			multiple: true,
			allowClear: true,
			optionQueryPath: 'q',
		},
	},
	{
		position: 10,
		name: 'acknowledged_by',
		label: 'fs.ams.list.filter.acknowledged',
		choices: [{ id: 'null', value: 'fs.ams.list.filter.unacknowledged' }],
		placeholder: 'fs.common.agents',
		inputType: 'multi-select-dropdown-field',
		renderInPlace: true,
		defaultField: true,
	},
	{
		position: 11,
		name: 'incident_id',
		fieldName: 'incident_id',
		label: 'fs.ams.list.association',
		inputType: 'power-select-field',
		defaultField: true,
		choices: [..._FILTER_OPTIONS_ASSOCIATION_STATUS],
	},
	{
		position: 12,
		name: 'suppressed',
		fieldName: 'suppressed',
		label: 'fs.ams.list.suppress.label',
		inputType: 'power-select-field',
		defaultField: true,
		choices: [
			{ id: 'true', value: 'fs.ams.list.suppress.suppressed' },
			{ id: 'false', value: 'fs.ams.list.suppress.unsuppressed' },
		],
	},
];

const _RESOURCE_FIELD_BASE = {
	position: 4,
	name: 'resource',
	inputType: 'auto-complete',
	optionTargetPath: 'resources',
	optionLabelPath: 'value',
	defaultField: true,
	link: '/api/_/ams/search/suggest/resource?context=resource',
	required: false,
	fieldOptions: {
		multiple: true,
		allowClear: true,
		optionQueryPath: 'term'
	},
};

const _ASSET_FIELD_BASE = {
	position: 9,
	name: 'asset_id',
	inputType: 'auto-complete',
	allowNull: true,
	optionTargetPath: 'services',
	optionLabelPath: 'value',
	defaultField: true,
	fieldOptions: {
		multiple: true,
		allowClear: true,
		optionQueryPath: 'search',
		getModifiedOptions: (choices) => choices.map(({ display_id, name }) => ({ id: display_id + "", value: name }))
	},
};

const ALERT_FILTER_FORM = {
  ..._ALERT_FILTER_FORM_BASE,
  fields: [
    ..._ALERT_FILTER_FIELDS_COMMON,
    {
      ..._RESOURCE_FIELD_BASE,
      label: 'fs.ams.attrs.resource',
    },
    {
      ..._ASSET_FIELD_BASE,
      label: 'fs.ams.attrs.impacted_service',
      link: '/api/_/services',
    },
  ],
};

const ALERT_FILTER_FORM_D42 = {
  ..._ALERT_FILTER_FORM_BASE,
  fields: [
    ..._ALERT_FILTER_FIELDS_COMMON,
    { ..._RESOURCE_FIELD_BASE, 
      label: 'fs.common.placeholder.modules.alert.alert_resource' },
    { 
      ..._ASSET_FIELD_BASE, 
      label: 'fs.ams.attrs.impacted_service_asset', 
      link: '/api/_/itam/businessservice/autocomplete',
	  optionQueryPath: null,
	  optionTargetPath: 'results',
	  optionLabelPath: 'text',
	  fieldOptions: {
		multiple: true,
		allowClear: true,
		modifySearchQuery: (_, url, term) => {
			const fullUrl = term
				? `${url}?advanced=name+CONTAINS+("${term}")&page=1&page_size=50`
				: `${url}?page=1&page_size=50`;
			return {
					url: fullUrl,
				term: ''
			};
		},
	  },
		
    },
  ],
};

export { ALERT_FILTER_FORM, ALERT_FILTER_FORM_D42 };
