import ENV from 'freshservice/config/environment';
import { getAutocompleteSearchUrl } from 'freshservice/utils/workspace';
import { WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP } from 'freshservice/constants/common/form-field-configs/default';
import { withWorkspaceId } from 'freshservice/utils/module-view';

const ALL_OR_ANY_OPTIONS = [
	{ id: 'all', labelKey: 'fs.common.module_views.advanced_view_query.match_all' },
	{ id: 'any', labelKey: 'fs.common.module_views.advanced_view_query.match_any' }
];

const ADV_FILTER_DEFAULT_FIELDS = {
	ticket : [
		'responder_id',
		'requester_id',
		'created_by',
		'department_id',
		'group_id',
		'created_at',
		'planned_start_date',
		'planned_end_date',
		'status',
		'category',
		'sub_category',
		'item_category',
		'priority',
		'urgency',
		'impact',
		'ticket_type',
		'source',
		'tags',
		'association_type',
		'updated_at',
		'closed_date',
		'resolved_date',
		'due_by_date',
		'fr_due_by_date',
		'watcher_ids',
		'share_type',
		'status_page_incident_id',
		'approval_status_id',
		'xla_score_level',
		'xla_score'
	],
	'requester': [
		'requester_vip',
		'requester_location_id',
		'requester_department_ids',
		'requester_dept_ids',
		'requester_requester_group_ids'
	],
	'service_item': [
		'catalog_item_ids',
		'catalog_category_ids'
	],
	'associated_assets': [
		'associated_assets',
		'associated_asset_types',
		'associated_assets_types',
		'associated_asset_managed_bys',
		'associated_asset_managed_by_groups'
	],
	'impacted_services': [
		'impacted_services',
		'impacted_services_types',
		'impacted_services_managed_bys',
		'impacted_services_managed_by_groups'
	],
	'associated_inventory': [
		'associated_itam_ci_managed_bys',
		'associated_itam_ci_managed_by_groups',
		'associated_itam_category'
	],
	'impacted_itam_services': [
		'impacted_itam_services_managed_bys',
		'impacted_itam_services_managed_by_groups',
		'impacted_itam_business_services',
		'impacted_itam_business_services_types'
	],
	'services': [
		'services',
		'services_types',
		'services_managed_bys',
		'services_managed_by_groups'
	],
	'change' : [
		'agent_id',
		'requester_id',
		'department_id',
		'group_id',
		'created_at',
		'planned_start_date',
		'planned_end_date',
		'status',
		'category',
		'sub_category',
		'item_category',
		'priority',
		'risk',
		'impact',
		'change_type',
		'approval_status',
		'watcher_ids',
		'change_window_id',
		'updated_at',
		'due_by_date'
	],
	workspace: ['workspace_state']
}

const SET_DATE_FIELDS = {
	fields: [
	{
		name: 'from',
		fieldOptions : { isFromDate : true },
		fields: []
	},
	{
		name: 'to',
		fieldOptions : { isFromDate : false },
		fields: []
	}
]};

const MULTIPLE_DD_OPERATORS = [ 'is_in', 'is_not_in'];

const BASIC_FILTER_ID = 'basic-filter';
const ADVANCED_FILTER_ID = 'advanced-filter';

const FILTER_TYPES = (intl) => {
	return [
		{
			id: BASIC_FILTER_ID,
			text: intl.t('fs.common.module_views.advanced_view_query.basic_filter')
		},
		{
			id: ADVANCED_FILTER_ID,
			text: intl.t('fs.common.module_views.advanced_view_query.advanced_filter')
		}
	]
};

const ADV_FILTER_AUTOCOMPLETE_FIELD_CONFIGS = (intl, currentAccount, workspaceId, module, selectedWorkspaces) => {
	const workspaceIds = selectedWorkspaces?.length ?  selectedWorkspaces.map(withWorkspaceId(id => +id)) : null;
	
	return {
		default_requester: {
			link: getAutocompleteSearchUrl({ workspaceId, module, path: 'search/autocomplete/requesters?all_users=true', setHost: true, currentAccount, workspaceIds }),
			placeholder: intl.t('fs.common.requester_name_or_email'),
			label: ENV.APP.mspEnabled ? intl.t('fs.modules.Contacts') : intl.t('fs.modules.Requesters'),
			optionsComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECT_OPTION,
			selectedItemComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECTED_OPTION
		},
		default_tags: ({workspaceId, module}) => ({
			link: getAutocompleteSearchUrl({ workspaceId, module, path: 'tags', setHost: true, currentAccount })
		}),
		default_department: {
			link: getAutocompleteSearchUrl({ workspaceId, module, path: 'search/autocomplete/departments', setHost: true, currentAccount, workspaceIds }),
			optionsComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECT_OPTION,
			selectedItemComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECTED_OPTION
		},
		default_created_by: {
			link: getAutocompleteSearchUrl({ workspaceId, module, path: 'search/autocomplete/requesters?all_users=true', setHost: true, currentAccount, workspaceIds }),
			placeholder: intl.t('fs.common.requester_name_or_email'),
			label: intl.t('fs.common.created_by'),
			optionsComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECT_OPTION,
			selectedItemComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECTED_OPTION
		},
		default_catalog_item_ids: {
			link: '/api/_/search/autocomplete/catalog_items?aurora_search=true',
			addEmptyOption: true
		},
		default_requester_department_ids: {
			link: getAutocompleteSearchUrl({ workspaceId, module, path: 'search/autocomplete/departments', setHost: true, currentAccount, workspaceIds }),
			addEmptyOption: true,
			optionsComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECT_OPTION,
			selectedItemComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECTED_OPTION
		},
		default_requester_requester_group_ids: {
			link: getAutocompleteSearchUrl({ workspaceId, module, path: 'api/_/requester_groups/autocomplete', setHost: true, currentAccount, workspaceIds }),
			optionTargetPath: 'requester_groups',
			addEmptyOption: true,
			optionsComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECT_OPTION,
			selectedItemComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECTED_OPTION
		},
		default_associated_assets: {
			link: "/api/_/search/assets",
			addEmptyOption: true,
			optionLabelPath: 'name'
		},
		default_impacted_services: {
			link: "/api/_/search/assets?asset_type_label=services",
			addEmptyOption: true,
			optionLabelPath: 'name'
		},
		default_associated_itam_devices: {
			link: '/api/_/itam/device/autocomplete',
			optionLabelPath: 'text'
		},
		default_associated_itam_device_physicalsubtypes: {
			link: '/api/_/itam/physicalsubtype/autocomplete',
			optionLabelPath: 'text'
		},
		default_associated_itam_assets: {
			link: '/api/_/itam/asset/autocomplete',
			optionLabelPath: 'text'
		},
		default_associated_itam_asset_types: {
			link: '/api/_/itam/assettype/autocomplete',
			optionLabelPath: 'text'
		},
		default_associated_itam_resources: {
			link: '/api/_/itam/resource/autocomplete',
			optionLabelPath: 'text'
		},
		default_impacted_itam_business_services: {
			link: '/api/_/itam/businessservice/autocomplete',
			optionLabelPath: 'text'
		},
		default_impacted_itam_business_services_types: {
			link: '/api/_/itam/businessservicetype/autocomplete',
			optionLabelPath: 'text'
		},
		default_requester_location_id: {
			link: getAutocompleteSearchUrl({ workspaceId,  module, path: 'api/_/search/autocomplete/locations', setHost: true, currentAccount, workspaceIds }),
			addEmptyOption: true,
			optionsComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECT_OPTION,
			selectedItemComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECTED_OPTION,
			optionLabelPath: 'value',
		}
	}
};

const LOCATION_FIELDS = [
	'default_requester_location_id'
];

const AGENT_DD_FIELD_TYPES = [
	'default_agent',
	'default_associated_asset_managed_bys',
	'default_impacted_services_managed_bys',
	'default_associated_itam_ci_managed_bys',
	'default_impacted_itam_services_managed_bys'
];


const GROUP_DD_FIELD_TYPES = [
	'default_group',
	'default_associated_asset_managed_by_groups',
	'default_impacted_services_managed_by_groups',
	'default_associated_itam_ci_managed_by_groups',
	'default_impacted_itam_services_managed_by_groups'
]

const ASSOCIATION_SEC_CHECKBOX_FIELDS = [
	'default_requester_vip'
];

const ASSOCIATION_SEC_DD_FIELDS_TO_ADD_EMPTY_CHOICE = [
	'default_catalog_category_ids',
	'default_associated_assets'
]

const ENHANCED_NESTED_FIELDS = [ // Add the field parent field names which would required key choices(choices for first level condition) for the nested field. (eg -> Associated inventory fields -> level 1: 'Inventory category' 'is' 'Assets' -> level 2: choices: 'Asset name', 'Type' (Nested field will have choices for first level condition)
	'associated_itam_category'
]

const VALID_WITH_NESTED_FIELDS = [ // Parent and nested field together are considered as a single field.
	'associated_itam_category'
]

const ENHANCED_NESTED_FIELDS_MAP = {
	'associated_itam_category': {
		'devices': ['associated_itam_devices', 'associated_itam_device_types', 'associated_itam_device_physicalsubtypes', 'associated_itam_device_virtualsubtypes'],
		'assets': ['associated_itam_assets', 'associated_itam_asset_types'],
		'resources': ['associated_itam_resources']
	}
}

const IMPACTED_SERVICES_AUTOCOMPLETE_FIELDS = [
	'impacted_itam_business_services', 'impacted_itam_business_services_types'
]

const DEVICE42_AUTOCOMPLETE_FIELDS = [
	'associated_itam_devices', 'associated_itam_device_physicalsubtypes', 'associated_itam_assets', 'associated_itam_asset_types', 'associated_itam_resources', ...IMPACTED_SERVICES_AUTOCOMPLETE_FIELDS
]

const MODIFIED_SEARCH_QUERY_FIELDS = [
	...DEVICE42_AUTOCOMPLETE_FIELDS
]

const ONE_CONDITION_RESTRICTED_ASSOCIATIONS = {
	ticket: [
		'service_item',
		'associated_assets',
		'impacted_services',
		'associated_inventory',
		'impacted_itam_services'
	],
	change: [
		'associated_assets',
		'services',
		'associated_inventory',
		'impacted_itam_services'
	]
}

const ADV_FILTER_DEFAULT_DATE_FIELDS_TO_KEY_MAP = {
	'created_at'		: 'created_at',
	'resolved_date'	: 'resolved_date',
	'updated_at'		: 'updated_at',
	'closed_date'		: 'closed_date',
	'due_by_date'		: 'due_by',
	'fr_due_by_date': 'fr_due_by'
};

const ADV_FILTER_DEFAULT_DATE_FIELDS = Object.keys(ADV_FILTER_DEFAULT_DATE_FIELDS_TO_KEY_MAP);

const ADV_FILTER_FIELD_TYPE_MAP = (currentAccount) => {
	return {
		default_requester: 'auto-complete',
		default_created_by: 'auto-complete',
		default_association_type: 'multi-dropdown',
		default_ticket_type: 'multi-dropdown',
		default_source: 'multi-dropdown',
		default_status: 'multi-dropdown',
		default_urgency: 'multi-dropdown',
		default_impact: 'multi-dropdown',
		default_priority: 'multi-dropdown',
		default_group: 'multi-dropdown',
		default_agent: 'multi-dropdown',
		default_department: currentAccount.hasFeature('department_search') ? 'auto-complete' : 'multi-dropdown',
		default_category: 'power-select-field',
		default_planned_start_date: 'date',
		default_planned_end_date: 'date',
		nested_field: 'power-select-field',
		custom_checkbox: 'checkbox',
		custom_number: 'number-decimal',
		custom_decimal: 'number-decimal',
		custom_dropdown: 'multi-dropdown',
		custom_multi_select_dropdown: 'multi-dropdown',
		custom_nested_dropdown: 'power-select-field',
		custom_date: 'date',
		custom_lookup: 'auto-complete',
		custom_multi_lookup: 'auto-complete',
		default_tags: 'auto-complete',
		default_dependent_date_range: 'date',
		default_resolved_date: 'date',
		default_updated_date: 'date',
		default_closed_date: 'date',
		default_due_by_date: 'date',
		default_fr_due_by_date: 'date',
		default_catalog_item_ids: 'auto-complete',
		default_catalog_category_ids: 'multi-dropdown',
		default_requester_vip: 'checkbox',
		default_requester_location_id: currentAccount.msp ? 'auto-complete' : 'multi-dropdown',
		// For ITSM, location field auto-complete is not supported. This needs to be addressed once location field is added to autocomplete fields for ITSM.
		default_requester_department_ids: currentAccount.hasFeature('department_search') ? 'auto-complete' : 'multi-dropdown',
		default_requester_requester_group_ids: 'auto-complete',
		default_associated_assets: 'auto-complete',
		default_associated_asset_types: 'multi-dropdown',
		default_associated_asset_managed_bys: 'multi-dropdown',
		default_associated_asset_managed_by_groups: 'multi-dropdown',
		default_impacted_services: 'auto-complete',
		default_impacted_services_types: 'multi-dropdown',
		default_impacted_services_managed_bys: 'multi-dropdown',
		default_impacted_services_managed_by_groups: 'multi-dropdown',
		default_status_page_incident: 'checkbox',
		default_change_window: 'multi-dropdown',
		default_approval_status: 'multi-dropdown',
		default_experience_score_level: 'multi-dropdown',
		default_xla_score: 'number-decimal',
		default_change_type: 'multi-dropdown',
		default_risk: 'multi-dropdown',
		default_workspace_state: 'multi-dropdown',
		default_associated_itam_ci_managed_bys: 'multi-dropdown',
		default_associated_itam_ci_managed_by_groups: 'multi-dropdown',
		default_associated_itam_category: 'checkbox',
		default_associated_itam_devices: 'auto-complete',
		default_associated_itam_device_types:'multi-dropdown',
		default_associated_itam_device_physicalsubtypes: 'auto-complete',
		default_associated_itam_device_virtualsubtypes: 'multi-dropdown',
		default_associated_itam_assets: 'auto-complete',
		default_associated_itam_asset_types: 'auto-complete',
		default_associated_itam_resources: 'auto-complete',
		default_impacted_itam_services_managed_bys: 'multi-dropdown',
		default_impacted_itam_services_managed_by_groups: 'multi-dropdown',
		default_impacted_itam_business_services: 'auto-complete',
		default_impacted_itam_business_services_types: 'auto-complete'
	}
};

const ADV_FILTERS_DATE_OPERATOR_TO_VALUE_CHOICES_MAP = (intl) => {
	return {
		'date': {
			'on': [
				{ id: 'today', value: intl.t('fs.common.date.today') },
				{ id: 'yesterday', value: intl.t('fs.common.date.yesterday') },
				{ id: 'tomorrow', value: intl.t('fs.common.date.tomorrow') },
				{ id: 'week', value: intl.t('fs.common.date.this_week') },
				{ id: 'month', value: intl.t('fs.common.date.this_month') },
				{ id: 'year', value: intl.t('fs.common.date.this_year') }
			],
			'in_the_last': [
				{ id: 'one_day', value: intl.t('fs.common.date.one_day') },
				{ id: 'one_week', value: intl.t('fs.common.date.one_week') },
				{ id: 'one_month', value: intl.t('fs.common.date.one_month') },
				{ id: 'two_months', value: intl.t('fs.common.date.two_months') },
				{ id: 'six_months', value: intl.t('fs.common.date.six_months') },
				{ id: 'one_year', value: intl.t('fs.common.date.one_year') }
			],
			'in_the_next': [
				{ id: 'one_day', value: intl.t('fs.common.date.one_day' )},
				{ id: 'one_week', value: intl.t('fs.common.date.one_week' )},
				{ id: 'one_month', value: intl.t('fs.common.date.one_month' )},
				{ id: 'two_months', value: intl.t('fs.common.date.two_months' )},
				{ id: 'six_months', value: intl.t('fs.common.date.six_months' )},
				{ id: 'one_year', value: intl.t('fs.common.date.one_year' )}
			]
		},
		'date-time' : {
			'on': [
				{ id: 'today', value: intl.t('fs.common.date.today' )},
				{ id: 'yesterday', value: intl.t('fs.common.date.yesterday' )},
				{ id: 'tomorrow', value: intl.t('fs.common.date.tomorrow' )},
				{ id: 'week', value: intl.t('fs.common.date.this_week' )},
				{ id: 'month', value: intl.t('fs.common.date.this_month' )},
				{ id: 'year', value: intl.t('fs.common.date.this_year' )}
			],
			'in_the_last': [
				{ id: '5', value: intl.t('fs.common.date.five_minutes' )},
				{ id: '15', value: intl.t('fs.common.date.fifteen_minutes' )},
				{ id: '30', value: intl.t('fs.common.date.thirty_minutes' )},
				{ id: '60', value: intl.t('fs.common.date.one_hour' )},
				{ id: '240', value: intl.t('fs.common.date.four_hours' )},
				{ id: '720', value: intl.t('fs.common.date.twelve_hours' )},
				{ id: 'one_day', value: intl.t('fs.common.date.one_day' )},
				{ id: 'one_week', value: intl.t('fs.common.date.one_week' )},
				{ id: 'one_month', value: intl.t('fs.common.date.one_month' )},
				{ id: 'two_months', value: intl.t('fs.common.date.two_months' )},
				{ id: 'six_months', value: intl.t('fs.common.date.six_months' )},
				{ id: 'one_year', value: intl.t('fs.common.date.one_year' )}
			],
			'in_the_next': [
				{ id: '5', value: intl.t('fs.common.date.five_minutes' )},
				{ id: '15', value: intl.t('fs.common.date.fifteen_minutes' )},
				{ id: '30', value: intl.t('fs.common.date.thirty_minutes' )},
				{ id: '60', value: intl.t('fs.common.date.one_hour' )},
				{ id: '240', value: intl.t('fs.common.date.four_hours' )},
				{ id: '720', value: intl.t('fs.common.date.twelve_hours' )},
				{ id: 'one_day', value: intl.t('fs.common.date.one_day' )},
				{ id: 'one_week', value: intl.t('fs.common.date.one_week' )},
				{ id: 'one_month', value: intl.t('fs.common.date.one_month' )},
				{ id: 'two_months', value: intl.t('fs.common.date.two_months' )},
				{ id: 'six_months', value: intl.t('fs.common.date.six_months' )},
				{ id: 'one_year', value: intl.t('fs.common.date.one_year' )}
			]
		}
	}
}

const ADV_FILTER_FIELD_TYPE_TO_OPERATORS_MAP = (intl) => {
	return {
		'checkbox': [
			{ value: 'is', text: intl.t('fs.common.module_views.advanced_view_query.operators.is'), valueFieldType: 'power-select-field' }
		],
		'multi-dropdown': [
			{ value: 'is_in', text: intl.t('fs.common.module_views.advanced_view_query.operators.includes'), valueFieldType: 'multi-dropdown' },
			{ value: 'is_not_in', text: intl.t('fs.common.module_views.advanced_view_query.operators.excludes'), valueFieldType: 'multi-dropdown' }
		],
		'auto-complete': [
			{ value: 'is_in', text: intl.t('fs.common.module_views.advanced_view_query.operators.includes'), valueFieldType: 'auto-complete' },
			{ value: 'is_not_in', text: intl.t('fs.common.module_views.advanced_view_query.operators.excludes'), valueFieldType: 'auto-complete' }
		],
		'date': [
			{ value: 'on', text: intl.t('fs.common.module_views.advanced_view_query.operators.on'), valueFieldType: 'power-select-field' },
			{ value: 'is_in_the_range', text: intl.t('fs.common.module_views.advanced_view_query.operators.between'), valueFieldType: 'date-range-field' },
			{ value: 'in_the_last', text: intl.t('fs.common.module_views.advanced_view_query.operators.in_the_last'), valueFieldType: 'power-select-field' },
			{ value: 'in_the_next', text: intl.t('fs.common.module_views.advanced_view_query.operators.in_the_next'), valueFieldType: 'power-select-field' }
		],
		'date-time': [
			{ value: 'on', text: intl.t('fs.common.module_views.advanced_view_query.operators.on'), valueFieldType: 'power-select-field' },
			{ value: 'is_in_the_range', text: intl.t('fs.common.module_views.advanced_view_query.operators.between'), valueFieldType: 'date-range-field' },
			{ value: 'in_the_last', text: intl.t('fs.common.module_views.advanced_view_query.operators.in_the_last'), valueFieldType: 'power-select-field' },
			{ value: 'in_the_next', text: intl.t('fs.common.module_views.advanced_view_query.operators.in_the_next'), valueFieldType: 'power-select-field' }
		],
		'number-decimal': [
			{ value: 'is', text: intl.t('fs.common.module_views.advanced_view_query.operators.equals'), valueFieldType: 'number-field' },
			{ value: 'is_not', text: intl.t('fs.common.module_views.advanced_view_query.operators.not_equals'), valueFieldType: 'number-field' },
			{ value: 'is_greater_than_or_equal', text: intl.t('fs.common.module_views.advanced_view_query.operators.greater_than_or_equal'), valueFieldType: 'number-field' },
			{ value: 'is_less_than_or_equal', text: intl.t('fs.common.module_views.advanced_view_query.operators.lesser_than_or_equal'), valueFieldType: 'number-field' },
		],
		'power-select-field': [
			{ value: 'is', text: intl.t('fs.common.module_views.advanced_view_query.operators.is'), valueFieldType: 'power-select-field' },
			{ value: 'is_in', text: intl.t('fs.common.module_views.advanced_view_query.operators.includes'), valueFieldType: 'multi-dropdown' },
			{ value: 'is_not_in', text: intl.t('fs.common.module_views.advanced_view_query.operators.excludes'), valueFieldType: 'multi-dropdown' }
		]
	}
}

const ASSOCIATION_TYPE = (intl, showUnassignedInChoices) => {
	let choices = [
		{ id: '1', value: intl.t('fs.tickets.association_types.child') },
		{ id: '2', value: intl.t('fs.tickets.association_types.parent') }
	];
	if (showUnassignedInChoices) {
		choices = [{ id: '-1', value: intl.t('fs.common.empty_option') } , ...choices];
	}
	return {
		name: 'association_type',
		label: intl.t('fs.common.association_type'),
		fieldType: 'default_association_type',
		defaultField: true,
		choices: choices
	}
};

const RESOLVED_DATE = (intl) => {
	return {
		name: 'resolved_date',
		label: intl.t('fs.common.resolved_date'),
		fieldType: 'default_resolved_date',
		defaultField: true
	}
};

const UPDATED_DATE = (intl) => {
	return {
		name: 'updated_at',
		label: intl.t('fs.common.last_modified_date'),
		fieldType: 'default_updated_date',
		defaultField: true
	}
};

const CLOSED_DATE = (intl) => {
	return {
		name: 'closed_date',
		label: intl.t('fs.common.closed_date'),
		fieldType: 'default_closed_date',
		defaultField: true
	}
};

const DUE_BY_DATE = (intl) => {
	return {
		name: 'due_by_date',
		label: intl.t('fs.common.due_by_date'),
		fieldType: 'default_due_by_date',
		defaultField: true
	}
};

const FR_DUE_BY_DATE = (intl) => {
	return {
		name: 'fr_due_by_date',
		label: intl.t('fs.common.fr_due_by_date'),
		fieldType: 'default_fr_due_by_date',
		defaultField: true
	}
};

const EXPERIENCE_SCORE_NUMBER_FIELD = (intl) => {
	return {
		name: 'xla_score',
		label: intl.t('fs.common.export_fields.ticket_fields.xla_score.title'),
		fieldType: 'default_xla_score',
		defaultField: true
	};
};

const changeModuleAddnAdvFilterFields = (intl, currentAccount) => {
	let fields = [
		UPDATED_DATE(intl),
	];
	if(currentAccount.isChangeSlaPolicyEnabled) {
		fields = [...fields, DUE_BY_DATE(intl)];
	}
	return fields;
};

const ADVANCED_FILTER_FIELDS = (module, intl, showUnassignedInChoices, currentAccount) => {
	const moduleAdvFields = {
		'ticket': [
			ASSOCIATION_TYPE(intl, showUnassignedInChoices),
			RESOLVED_DATE(intl),
			UPDATED_DATE(intl),
			CLOSED_DATE(intl),
			DUE_BY_DATE(intl),
			FR_DUE_BY_DATE(intl),
			currentAccount.hasTempFeature('itsm_ticket_xla_policy') && EXPERIENCE_SCORE_NUMBER_FIELD(intl)
			// Add other fields as needed
		],
		'change': changeModuleAddnAdvFilterFields(intl, currentAccount)
		// Add other modules as needed
	};

	return moduleAdvFields[module].filter(Boolean);
};

const ADVANCED_ITAM_FILTER_FIELD_TO_ROUTE_MAP = {
	'associated_itam_devices': 'device',
	'associated_itam_device_physicalsubtypes': 'physicalsubtype',
	'associated_itam_assets': 'asset',
	'associated_itam_asset_types': 'assettype',
	'associated_itam_resources':  'resource',
	'impacted_itam_business_services': 'businessservice',
	'impacted_itam_business_services_types': 'businessservicetype'
}

const ADV_FILTER_FILTERS_TO_SHOW_WORKSPACE_NAME = [
	'department_id',
	'requester_id',
	'requester_location_id',
	'requester_department_ids',
	'requester_requester_group_ids'
];

export { 
	FILTER_TYPES,
	ADV_FILTER_DEFAULT_FIELDS,
	BASIC_FILTER_ID,
	ADVANCED_FILTER_ID,
	ALL_OR_ANY_OPTIONS,
	SET_DATE_FIELDS,
	MULTIPLE_DD_OPERATORS,
	ADV_FILTER_AUTOCOMPLETE_FIELD_CONFIGS,
	ADV_FILTER_FIELD_TYPE_MAP,
	ADV_FILTERS_DATE_OPERATOR_TO_VALUE_CHOICES_MAP,
	ADV_FILTER_FIELD_TYPE_TO_OPERATORS_MAP,
	LOCATION_FIELDS,
	AGENT_DD_FIELD_TYPES,
	GROUP_DD_FIELD_TYPES,
	ASSOCIATION_SEC_CHECKBOX_FIELDS,
	ASSOCIATION_SEC_DD_FIELDS_TO_ADD_EMPTY_CHOICE,
	ONE_CONDITION_RESTRICTED_ASSOCIATIONS,
	ADVANCED_FILTER_FIELDS,
	ADV_FILTER_DEFAULT_DATE_FIELDS_TO_KEY_MAP,
	ADV_FILTER_DEFAULT_DATE_FIELDS,
	ADVANCED_ITAM_FILTER_FIELD_TO_ROUTE_MAP,
	ADV_FILTER_FILTERS_TO_SHOW_WORKSPACE_NAME,
	IMPACTED_SERVICES_AUTOCOMPLETE_FIELDS,
	ENHANCED_NESTED_FIELDS,
	ENHANCED_NESTED_FIELDS_MAP,
	DEVICE42_AUTOCOMPLETE_FIELDS,
	MODIFIED_SEARCH_QUERY_FIELDS,
	VALID_WITH_NESTED_FIELDS
}
