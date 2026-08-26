import { ALERT_FILTER_FIELDS } from './module-view-alert';

const FIELD_NAME_ALIAS = {
	group: 'group_id',
	agent: 'responder_id',
	requester: 'requester_id',
	requesterId: 'requester_id',
	department: 'department_id'
}

const OVERRIDE_FIELD_NAME_ALIAS = {
	'problem': {
		agent: 'agent_id',
	},
	'change': {
		agent: 'agent_id',
		change_window: 'change_window_id',
	},
	'release': {
		agent: 'agent_id'
	}
};

// IS_PROVIDED_FIELDS are used for fields which requires operators (is_provided or is_not_provided)
// needs to be changed whenever the value gets changes and sent in the query hash for filters.
// Its generally used for checking NULL and NOT_NULL for columns in db.
const IS_PROVIDED_FIELDS = {
	ticket: ['status_page_incident_id']
};

const getFieldNameAlias = function (module) {
	if (module && OVERRIDE_FIELD_NAME_ALIAS[module] !== undefined) {
		return { ...FIELD_NAME_ALIAS, ...OVERRIDE_FIELD_NAME_ALIAS[module] };
	}
	return FIELD_NAME_ALIAS;
};

const PCR_MODULES = ['problem', 'change', 'release'];
const EMPLOYEE_JOURNEY_MODULES = ['onboarding-request', 'offboarding-request', 'journey-request', 'journey-request-activity'];
const PCR_DEFAULT_VIEW_STRINGS = ['my_open', 'unassigned', 'change_requested', 'closed', 'known_error', 'release_requested'];

const DATE_CHOICES = [
	{ id: '-1', label: 'fs.common.any' },
	{ id: '5', label: 'fs.common.date.within_five_minutes' },
	{ id: '15', label: 'fs.common.date.within_fifteen_minutes' },
	{ id: '30', label: 'fs.common.date.within_thirty_minutes' },
	{ id: '60', label: 'fs.common.date.within_one_hour' },
	{ id: '240', label: 'fs.common.date.within_four_hours' },
	{ id: '720', label: 'fs.common.date.within_twelve_hours' },
	{ id: '1440', label: 'fs.common.date.within_twentyfour_hours' },
	{ id: 'today', label: 'fs.common.date.today' },
	{ id: 'yesterday', label: 'fs.common.date.yesterday' },
	{ id: 'week', label: 'fs.common.date.this_week' },
	{ id: 'month', label: 'fs.common.date.this_month' },
	{ id: 'two_months', label: 'fs.common.date.last_two_months' },
	{ id: 'six_months', label: 'fs.common.date.last_six_months' },
	{ id: 'created_at_time_period', label: 'fs.common.date.time_period', dependentIds: { field: ['created_at_date_range'] } }
]

const DATE_CHOICES_ABOVE_24HRS = [
	{ id: '1440', label: 'fs.common.date.within_twentyfour_hours' },
	{ id: 'today', label: 'fs.common.date.today' },
	{ id: 'yesterday', label: 'fs.common.date.yesterday' },
	{ id: 'week', label: 'fs.common.date.this_week' },
	{ id: 'month', label: 'fs.common.date.this_month' },
	{ id: 'two_months', label: 'fs.common.date.last_two_months' },
	{ id: 'six_months', label: 'fs.common.date.last_six_months' }
]

const STATUS_CHOICES = [
	{ id: 1, value: 'fs.common.open', choice_options: {deleted: "false"} },
	{ id: 2, value: 'fs.common.in_progress', choice_options: {deleted: "false"}  },
	{ id: 3, value: 'fs.common.modules.tasks.status_3', choice_options: {deleted: "false"}  }
]

const STATUS_PAGE_INCIDENT_CHOICES = {
	1: 'is_provided',
	2: 'is_not_provided'
}

const USER_FILTER_LIMIT = 3;
const USER_FILTER_NEW_LIMIT = 25;
const AUTOCOMPLETE_FIELDS = [
	'requester_id',
	'department',
	'department_id', //Handling for fieldName alias case for department
	'taskable_id',
	'created_by',
	'requester_department_ids',
	'requester_requester_group_ids',
	'catalog_item_ids',
	'associated_assets',
	'impacted_services',
	'services',
	'requested_for_id',
	'associated_itam_devices',
	'associated_itam_device_physicalsubtypes',
	'associated_itam_assets',
	'associated_itam_asset_types',
	'associated_itam_resources',
	'impacted_itam_business_services',
	'impacted_itam_business_services_types'
];

/***
 * Modules which renders workspace/client field as autocomplete field in their filters
 */
const MODULES_WITH_WS_AUTOCOMPLETE = ['ticket', 'task', 'board'];

const MODULES_WITH_MULTI_WORKSPACE = ['journey-request'];

const WORKSPACE_AUTOCOMPLETE_FIELDS = ['workspace_id', 'parent_workspace_id'];

const MODULE_VIEW_VISIBILITY = {
	ALL_AGENTS: 1,
	GROUP_AGENTS: 2,
	ONLY_ME: 3,
};

// column customizer start
const TABLE_HEADERS_SEARCH_DEBOUNCE = 300;
const TABLE_MAX_ALLOWED_HEADERS = 20;
const TABLE_VIEW_TYPES = {
	table: 'table',
	compact: 'compact'
};

const COLUMN_CUSTOMIZER = {
	TABLE_HEADERS_SEARCH_DEBOUNCE: TABLE_HEADERS_SEARCH_DEBOUNCE,
	TABLE_MAX_ALLOWED_HEADERS: TABLE_MAX_ALLOWED_HEADERS,
	TABLE_VIEW_TYPES: TABLE_VIEW_TYPES,
}

const COLUMN_CUSTOMIZER_EVENTS = {
	DATA_INIT: 'onColumnCustomizerDataInit',
	REFRESH_DATA: 'onColumnCustomizerRefreshData',
	COL_UPDATED: 'onColumnCustomizerColUpdated',
	COL_REMOVED: 'onColumnCustomizerColRemoved',
	DESTROY: 'onColumnCustomizerDestroyed',
	CLOSE: 'onColumnCustomizerClosed'
}
// column customizer end

const DEFAULT_STATUS_CHOICES = [{ id: 0, value: 'fs.common.all_unresolved' }];
const DEFAULT_AGENT_CHOICES = [{ id: 0, value: 'fs.common.me', deleted: false }, { id: -1, value: 'fs.common.unassigned', deleted: false }];
const DEFAULT_GROUP_CHOICES = [{ id: '0', value: 'fs.common.my_groups' }, { id: '-1', value: 'fs.common.unassigned' }];
const FIELD_ORDER = ['workspace_id', 'maintenance_window', 'cab_meeting', 'blackout_window', 'itil_changes', 'responder_id', 'agent_id', 'requester_id', 'department_id', 'group_id', 'created_at', 'planned_start_date', 'planned_end_date', 'created_by', 'due_by', 'fr_due_by', 'status', 'priority', 'urgency', 'impact', 'risk', 'approval_status', 'change_type', 'ticket_type', 'release_type', 'source', 'tags', 'category', 'known_error'];

const CREATED_AT_FIELD = {
	name: 'created_at',
	label: 'fs.common.created',
	fieldType: 'default_dependent_date_range',
	defaultField: true,
	choices: DATE_CHOICES
}

const CLIENT_STATE_CHOICES = [
	{
		id: 1,
		value: 'fs.clients.list.status.active',
		deleted: false
	}, {
		id: 3,
		value: 'fs.clients.list.status.inactive',
		deleted: false
	}
];

const DEFAULT_FIELDS = {
	ticket: [
		{
			name: 'created_at',
			label: 'fs.common.created',
			fieldType: 'default_dependent_date_range',
			defaultField: true,
			choices: [
				{ id: '-1', label: 'fs.common.any' },
				{ id: '5', label: 'fs.common.date.within_five_minutes' },
				{ id: '15', label: 'fs.common.date.within_fifteen_minutes' },
				{ id: '30', label: 'fs.common.date.within_thirty_minutes' },
				{ id: '60', label: 'fs.common.date.within_one_hour' },
				{ id: '240', label: 'fs.common.date.within_four_hours' },
				{ id: '720', label: 'fs.common.date.within_twelve_hours' },
				{ id: '1440', label: 'fs.common.date.within_twentyfour_hours' },
				{ id: 'today', label: 'fs.common.date.today' },
				{ id: 'yesterday', label: 'fs.common.date.yesterday' },
				{ id: 'week', label: 'fs.common.date.this_week' },
				{ id: 'month', label: 'fs.common.date.this_month' },
				{ id: 'two_months', label: 'fs.common.date.last_two_months' },
				{ id: 'six_months', label: 'fs.common.date.last_six_months' },
				{ id: 'created_at_time_period', label: 'fs.common.date.time_period', dependentIds: { field: ['created_at_date_range'] } }
			]
		},
		{
			name: 'tags',
			label: 'fs.common.tags',
			fieldType: 'default_tags',
			defaultField: true
		},
		{
			name: 'due_by',
			label: 'fs.common.due_by',
			fieldType: 'default_due_by',
			defaultField: true,
			choices: [
				{ id: '1', value: 'fs.common.date.overdue' },
				{ id: '2', value: 'fs.common.date.due_today' },
				{ id: '3', value: 'fs.common.date.tomorrow' },
				{ id: '4', value: 'fs.common.date.next_8_hours' }
			]
		},
		{
			name: 'fr_due_by',
			label: 'fs.common.fr_due_by',
			fieldType: 'default_fr_due_by',
			defaultField: true,
			choices: [
				{ id: '1', value: 'fs.common.date.overdue' },
				{ id: '2', value: 'fs.common.date.due_today' }
			]
		}
	],
	problem: [
		{
			name: 'created_at',
			label: 'fs.common.created',
			fieldType: 'default_dependent_date_range',
			defaultField: true,
			choices: DATE_CHOICES
		},
		{
			name: 'known_error',
			label: 'fs.problems.known_issue',
			fieldType: 'default_known_error',
			defaultField: true,
			choices: [
				{ id: '1', value: 'fs.problems.mark_as_known_issue' }
			]
		}
	],
	change: [
		{
			name: 'created_at',
			label: 'fs.common.created',
			fieldType: 'default_dependent_date_range',
			defaultField: true,
			choices: DATE_CHOICES
		},
		{
			name: 'approval_status',
			label: 'fs.common.export_fields.ticket_fields.approval_status',
			fieldType: 'default_approval_status',
			defaultField: true,
			choices: [
				{ id: '0', value: 'fs.common.approval.status.requested' },
				{ id: '1', value: 'fs.common.approval.status.approved' },
				{ id: '2', value: 'fs.common.approval.status.rejected' },
				{ id: '3', value: 'fs.common.approval.status.cancelled_default' },
				{ id: '4', value: 'fs.common.approval.status.not_requested' }
			]
		}
	],
	release: [
		{
			name: 'created_at',
			label: 'fs.common.created',
			fieldType: 'default_dependent_date_range',
			defaultField: true,
			choices: DATE_CHOICES
		},
		{
			name: 'requester',
			label: 'fs.common.requester',
			fieldType: 'default_requester',
			defaultField: true
		}
	],
	alert: [],
	task: [
		{
			name: "task_properties",
			fieldName: "task_properties",
			label: 'fs.tasks.task_properties',
			fieldType: "default_text_field",
			defaultField: true,
			content: "fs.tasks.task_properties",
			displayedToAgents: true,
			fieldClasses: 'task-type'
		},
		{
			name: 'workspace_id',
			fieldName: "workspace_id",
			label: 'fs.common.workspace',
			fieldType: "default_workspace",
			defaultField: true,
			choices: []
		},
		{
			name: 'owner_id',
			fieldName: "owner_id",
			label: 'fs.common.agent',
			fieldType: 'default_agent',
			defaultField: true,
			choices: []
		},
		{
			name: 'group',
			fieldName: "group_id",
			label: 'fs.common.group',
			fieldType: 'default_group',
			defaultField: true,
			choices: []
		},
		{
			name: 'status',
			fieldName: "status",
			label: 'fs.common.status',
			fieldType: 'default_status',
			defaultField: true,
			choices: [...STATUS_CHOICES]
		},
		{
			name: 'created_at',
			fieldName: "created_at",
			label: 'fs.common.created',
			fieldType: 'default_dependent_date_range',
			defaultField: true,
			choices: [
				{ id: '-1', label: 'fs.common.any' },
				{ id: '60', label: 'fs.common.date.within_one_hour' },
				{ id: '240', label: 'fs.common.date.within_four_hours' },
				{ id: '1440', label: 'fs.common.date.within_twentyfour_hours' },
				{ id: 'today', label: 'fs.common.date.today' },
				{ id: 'yesterday', label: 'fs.common.date.yesterday' },
				{ id: 'week', label: 'fs.common.date.this_week' },
				{ id: 'month', label: 'fs.common.date.this_month' },
				{ id: 'six_months', label: 'fs.common.date.last_six_months' },
				{ id: 'created_at_time_period', label: 'fs.common.date.time_period', dependentIds: { field: ['created_at_date_range'] } }
			]
		},
		{
			name: 'due_date',
			fieldName: "due_date",
			label: 'fs.common.due_by',
			fieldType: 'default_dependent_date_range',
			defaultField: true,
			choices: [
				{ id: '-1', label: 'fs.common.any' },
				{ id: '1', label: 'fs.common.date.overdue' },
				{ id: '2', label: 'fs.common.date.due_today' },
				{ id: '3', label: 'fs.common.date.tomorrow' },
				{ id: '4', label: 'fs.common.date.next_8_hours' },
				{ id: '5', label: 'fs.common.date.upcoming' },
				{ id: 'due_date_time_period', label: 'fs.common.date.time_period', dependentIds: { field: ['due_date_date_range'] } }
			]
		},
		{
			name: 'planned_start_date',
			fieldName: 'planned_start_date',
			fieldType: 'default_workload_date',
			label: 'fs.common.due_by',
			defaultField: true,
			choices: []
		},
		{
			name: 'planned_end_date',
			fieldName: 'planned_end_date',
			fieldType: 'default_workload_date',
			label: 'fs.common.due_by',
			defaultField: true,
			choices: []
		},
		{
			name: "taskable_id",
			fieldName: "taskable_id",
			label: 'fs.tasks.parent',
			fieldType: "default_tags",
			defaultField: true,
			optionQueryPath: 'term'
		},
		{
			name: "parent_properties",
			fieldName: "parent_properties",
			label: 'fs.tasks.parent_properties',
			fieldType: "default_text_field",
			defaultField: true,
			content: "fs.tasks.parent_properties",
			displayedToAgents: true
		},
		{
			name: 'parent_workspace_id',
			fieldName: "parent_workspace_id",
			label: 'fs.common.workspace',
			fieldType: "default_workspace",
			defaultField: true,
			choices: []
		},
		{
			name: 'parent_owner_id',
			fieldName: "parent_owner_id",
			label: 'fs.common.agent',
			fieldType: 'default_agent',
			defaultField: true,
			choices: []
		},
		{
			name: 'parent_group_id',
			fieldName: "parent_group_id",
			label: 'fs.common.group',
			fieldType: 'default_group',
			defaultField: true,
			choices: []
		},
		{
			name: 'parent_status_id',
			fieldName: "parent_status_id",
			label: 'fs.common.status',
			fieldType: 'default_status',
			defaultField: true,
			choices: [...STATUS_CHOICES]
		}
	],
	asset: [],
	"onboarding-request": [
		CREATED_AT_FIELD
	],
	"offboarding-request": [
		CREATED_AT_FIELD
	],
	"journey-request": [],
	"journey-request-activity": [],
	workspace: [
		{
			name: 'state',
			label: 'fs.common.status',
			fieldType: 'default_status',
			defaultField: true,
			choices: CLIENT_STATE_CHOICES
		},
		{
			name: 'created_at',
			label: 'fs.common.created',
			fieldType: 'default_dependent_date_range',
			defaultField: true,
			choices: [
				{ id: '-1', label: 'fs.common.any' },
				{ id: '5', label: 'fs.common.date.within_five_minutes' },
				{ id: '15', label: 'fs.common.date.within_fifteen_minutes' },
				{ id: '30', label: 'fs.common.date.within_thirty_minutes' },
				{ id: '60', label: 'fs.common.date.within_one_hour' },
				{ id: '240', label: 'fs.common.date.within_four_hours' },
				{ id: '720', label: 'fs.common.date.within_twelve_hours' },
				{ id: '1440', label: 'fs.common.date.within_twentyfour_hours' },
				{ id: 'today', label: 'fs.common.date.today' },
				{ id: 'yesterday', label: 'fs.common.date.yesterday' },
				{ id: 'week', label: 'fs.common.date.this_week' },
				{ id: 'month', label: 'fs.common.date.this_month' },
				{ id: 'two_months', label: 'fs.common.date.last_two_months' },
				{ id: 'six_months', label: 'fs.common.date.last_six_months' },
				{ id: 'created_at_time_period', label: 'fs.common.date.time_period', dependentIds: { field: ['created_at_date_range'] } }
			]
		},
	]
};

const WATCHER_FILTER_FIELDS = [
	{
		name: 'watcher_ids',
		fieldType: 'default_watcher_ids',
		defaultField: true
	},
	{
		name: 'share_type',
		fieldType: 'default_share_type',
		defaultField: true
	}
];

const STATUS_PAGE_INCIDENT_FILTER_FIELD = (intl) => {
	return {
		name: 'status_page_incident_id',
		label: intl.t('fs.common.status_page_incident'),
		fieldType: 'default_status_page_incident',
		defaultField: true,
		choices: [
			{ id: STATUS_PAGE_INCIDENT_CHOICES[1], value: intl.t('fs.common.published') },
			{ id: STATUS_PAGE_INCIDENT_CHOICES[2], value: intl.t('fs.common.not_published') },
		]
	}
};

/** Appended in module-fields when `itsm_ticket_xla_policy` temp feature is enabled */
const TICKET_XLA_SCORE_LEVEL_DEFAULT_FIELD = (intl) => {
	return {
		name: 'xla_score_level',
		label: intl.t('fs.common.export_fields.ticket_fields.xla_score.levels.title'),
		fieldType: 'default_experience_score_level',
		defaultField: true,
		choices: [
			{ id: 'excellent', value: intl.t('fs.common.export_fields.ticket_fields.xla_score.levels.excellent') },
			{ id: 'good', value: intl.t('fs.common.export_fields.ticket_fields.xla_score.levels.good') },
			{ id: 'average', value: intl.t('fs.common.export_fields.ticket_fields.xla_score.levels.average') },
			{ id: 'poor', value: intl.t('fs.common.export_fields.ticket_fields.xla_score.levels.poor') }
		]
	};
};

const CREATED_BY_FIELD = (intl) => {
	return {
		name: 'created_by',
		label: intl.t('fs.common.created_by'),
		fieldType: 'default_created_by',
		defaultField: true,
		nestedFields: [],
		exportLabel: intl.t('fs.common.created_by')
	}
};

// onboarding and offboarding requests modules
const EMPLOYEE_JOURNEY_MODULES_DEFAULT_CONDITION_HASH = {
	requester_id: {
		condition: 'requester_id',
		operator: 'is_in',
		type: 'default',
	},
	status: {
		condition: 'status',
		operator: 'is_in',
		type: 'default',
	},
	created_at: {
		condition: 'created_at',
		operator: 'is_greater_than',
		type: 'default',
	},
	ticket_id: {
		condition: 'ticket_id',
		operator: 'is',
		type: 'default',
	}
};

const JOURNEY_REQUEST_DEFAULT_CONDITION_HASH = {
	status: {
		condition: 'status',
		operator: 'is_in',
		type: 'default',
	},
	type: {
		condition: 'type',
		operator: 'is_in',
		type: 'default',
	},
	requester_id: {
		condition: 'requester_id',
		operator: 'is_in',
		type: 'default',
	},
	owner_id: {
		condition: 'owner_id',
		operator: 'is_in',
		type: 'default',
	},
	requested_for_id: {
		condition: 'requested_for_id',
		operator: 'is_in',
		type: 'default',
	},
	created_at: {
		condition: 'created_at',
		operator: 'with_in',
		type: 'default',
	},
	end_date: {
		condition: 'end_date',
		operator: 'with_in',
		type: 'default',
	}
};

const POST_INCIDENT_REPORT_DEFAULT_CONDITION_HASH = {
	workspace_id: {
		condition: 'workspace_id',
		operator: 'is',
		type: 'default',
	},
	state: {
		condition: 'state',
		operator: 'is_in',
		type: 'default',
	},
	approval_status: {
		condition: 'approval_status',
		operator: 'is_in',
		type: 'default',
	},
	updated_by: {
		condition: 'updated_by',
		operator: 'is_in',
		type: 'default'
	},
	created_at: {
		condition: 'created_at',
		operator: 'is_greater_than',
		type: 'default',
	},
	impacted_services: {
		condition: 'impacted_services',
		operator: 'is_in',
		type: 'default',
	},
}

const JOURNEY_REQUEST_ACTIVITY_DEFAULT_CONDITION_HASH = {
	type: {
		condition: 'type',
		operator: 'is_in',
		type: 'default'
	},
	assignee_id: {
		condition: 'assignee_id',
		operator: 'is_in',
		type: 'default'
	},
	status: {
		condition: 'status',
		operator: 'is_in',
		type: 'default'
	},
	state: {
		condition: 'state',
		operator: 'due_by_op',
		type: 'default'
	},
	due_date: {
		condition: 'due_date',
		operator: 'with_in',
		type: 'default'
	},
	journey_request_status: {
		condition: 'journey_request_status',
		operator: 'is_in',
		type: 'default'
	},
	journey_request_type: {
		condition: 'journey_request_type',
		operator: 'is_in',
		type: 'default'
	}
}

const CONDITION_HASH_FOR_DEFAULT_FIELDS = {
	workspace: {
		state: {
			condition: 'state',
			operator: 'is_in',
			type: 'default'
		},
		created_at: {
			condition: 'created_at',
			operator: 'is_greater_than',
			type: 'default'
		}
	},
	ticket: {
		workspace_id: {
			condition: 'workspace_id',
			operator: 'is',
			type: 'default',
		},
		responder_id: {
			condition: 'responder_id',
			operator: 'is_in',
			type: 'default',
		},
		requester_id: {
			condition: 'requester_id',
			operator: 'is_in',
			type: 'default',
		},
		created_by: {
			condition: 'created_by',
			operator: 'is_in',
			type: 'default',
		},
		department_id: {
			condition: 'department_id',
			operator: 'is_in',
			type: 'default',
		},
		group_id: {
			condition: 'group_id',
			operator: 'is_in',
			type: 'default',
		},
		// not present in fields json
		created_at: {
			condition: 'created_at',
			operator: 'is_greater_than',
			type: 'default',
		},
		planned_start_date: {
			condition: 'planned_start_date',
			operator: 'is_greater_than',
			type: 'default',
		},
		planned_end_date: {
			condition: 'planned_end_date',
			operator: 'is_greater_than',
			type: 'default',
		},
		// not present in fields json
		due_by: {
			condition: 'due_by',
			operator: 'due_by_op',
			type: 'default',
		},
		// not present in fields json
		fr_due_by: {
			condition: 'fr_due_by',
			operator: 'due_by_op',
			type: 'default',
		},
		status: {
			condition: 'status',
			operator: 'is_in',
			type: 'default',
		},
		category: {
			condition: 'category',
			operator: 'is',
			type: 'default',
		},
		sub_category: {
			condition: 'sub_category',
			operator: 'is',
			type: 'default',
		},
		item_category: {
			condition: 'item_category',
			operator: 'is',
			type: 'default',
		},
		priority: {
			condition: 'priority',
			operator: 'is_in',
			type: 'default',
		},
		urgency: {
			condition: 'urgency',
			operator: 'is_in',
			type: 'default',
		},
		impact: {
			condition: 'impact',
			operator: 'is_in',
			type: 'default',
		},
		ticket_type: {
			condition: 'ticket_type',
			operator: 'is_in',
			type: 'default',
		},
		source: {
			condition: 'source',
			operator: 'is_in',
			type: 'default',
		},
		tags: {
			condition: 'tags',
			operator: 'is_in',
			type: 'default',
		},
		watcher_ids: {
			condition: 'watcher_ids',
			operator: 'is_in',
			type: 'default',
		},
		share_type: {
			condition: 'share_type',
			operator: 'is',
			type: 'default',
		},
		status_page_incident_id: {
			condition: 'status_page_incident_id',
			operator: 'is',
			type: 'default',
		},
		work_schedule_id: {
			condition: 'work_schedule_id',
			operator: 'is_in',
			type: 'default'
		},
		agent_license_type: {
			condition: 'agent_license_type',
			operator: 'is_in',
			type: 'default'
		},
		location_id: {
			condition: 'location_id',
			operator: 'is_in',
			type: 'default'
		},
		xla_score_level: {
			condition: 'xla_score_level',
			operator: 'is_in',
			type: 'default'
		},
		xla_score: {
			condition: 'xla_score',
			operator: 'is',
			type: 'default'
		}
	},
	problem: {
		workspace_id: {
			condition: 'workspace_id',
			operator: 'is',
			type: 'default',
		},
		agent_id: {
			condition: 'agent_id',
			operator: 'is_in',
			type: 'default',
		},
		requester_id: {
			condition: 'requester_id',
			operator: 'is_in',
			type: 'default',
		},
		department_id: {
			condition: 'department_id',
			operator: 'is_in',
			type: 'default',
		},
		group_id: {
			condition: 'group_id',
			operator: 'is_in',
			type: 'default',
		},
		status: {
			condition: 'status',
			operator: 'is_in',
			type: 'default',
		},
		category: {
			condition: 'category',
			operator: 'is',
			type: 'default',
		},
		sub_category: {
			condition: 'sub_category',
			operator: 'is',
			type: 'default',
		},
		item_category: {
			condition: 'item_category',
			operator: 'is',
			type: 'default',
		},
		priority: {
			condition: 'priority',
			operator: 'is_in',
			type: 'default',
		},
		urgency: {
			condition: 'urgency',
			operator: 'is_in',
			type: 'default',
		},
		impact: {
			condition: 'impact',
			operator: 'is_in',
			type: 'default',
		},
		source: {
			condition: 'source',
			operator: 'is_in',
			type: 'default',
		},
		// not present in fields json
		created_at: {
			condition: 'created_at',
			operator: 'is_greater_than',
			type: 'default',
		},
		planned_start_date: {
			condition: 'planned_start_date',
			operator: 'is_greater_than',
			type: 'default',
		},
		planned_end_date: {
			condition: 'planned_end_date',
			operator: 'is_greater_than',
			type: 'default',
		},
		known_error: {
			condition: 'known_error',
			operator: 'is',
			type: 'default',
		},
		watcher_ids: {
			condition: 'watcher_ids',
			operator: 'is_in',
			type: 'default',
		}
	},
	change: {
		workspace_id: {
			condition: 'workspace_id',
			operator: 'is',
			type: 'default',
		},
		agent_id: {
			condition: 'agent_id',
			operator: 'is_in',
			type: 'default',
		},
		// This `responder_id` field is needed inside view-query-form of work calender `change` module
		// TODO: will remove this once `responder_id` is renamed to `agent_id` in work-calendar at all places for `change` module
		responder_id: {
			condition: 'responder_id',
			operator: 'is_in',
			type: 'default',
		},
		requester_id: {
			condition: 'requester_id',
			operator: 'is_in',
			type: 'default',
		},
		department_id: {
			condition: 'department_id',
			operator: 'is_in',
			type: 'default',
		},
		group_id: {
			condition: 'group_id',
			operator: 'is_in',
			type: 'default',
		},
		created_at: {
			condition: 'created_at',
			operator: 'is_greater_than',
			type: 'default',
		},
		planned_start_date: {
			condition: 'planned_start_date',
			operator: 'is_greater_than',
			type: 'default',
		},
		planned_end_date: {
			condition: 'planned_end_date',
			operator: 'is_greater_than',
			type: 'default',
		},
		status: {
			condition: 'status',
			operator: 'is_in',
			type: 'default',
		},
		category: {
			condition: 'category',
			operator: 'is',
			type: 'default',
		},
		sub_category: {
			condition: 'sub_category',
			operator: 'is',
			type: 'default',
		},
		item_category: {
			condition: 'item_category',
			operator: 'is',
			type: 'default',
		},
		priority: {
			condition: 'priority',
			operator: 'is_in',
			type: 'default',
		},
		risk: {
			condition: 'risk',
			operator: 'is_in',
			type: 'default',
		},
		impact: {
			condition: 'impact',
			operator: 'is_in',
			type: 'default',
		},
		change_type: {
			condition: 'change_type',
			operator: 'is_in',
			type: 'default',
		},
		approval_status: {
			condition: 'approval_status',
			operator: 'is_in',
			type: 'default',
		},
		maintenance_window: {
			condition: 'maintenance_window',
			operator: 'is',
			type: 'default',
		},
		cab_meeting: {
			condition: 'cab_meeting',
			operator: 'is',
			type: 'default',
		},
		blackout_window: {
			condition: 'blackout_window',
			operator: 'is',
			type: 'default',
		},
		itil_changes: {
			condition: 'itil_changes',
			operator: 'is',
			type: 'default',
		},
		watcher_ids: {
			condition: 'watcher_ids',
			operator: 'is_in',
			type: 'default',
		},
		change_window_id: {
			condition: 'change_window_id',
			operator: 'is_in',
			type: 'default',
		}
	},
	release: {
		workspace_id: {
			condition: 'workspace_id',
			operator: 'is',
			type: 'default',
		},
		agent_id: {
			condition: 'agent_id',
			operator: 'is_in',
			type: 'default',
		},
		department_id: {
			condition: 'department_id',
			operator: 'is_in',
			type: 'default',
		},
		group_id: {
			condition: 'group_id',
			operator: 'is_in',
			type: 'default',
		},
		status: {
			condition: 'status',
			operator: 'is_in',
			type: 'default',
		},
		category: {
			condition: 'category',
			operator: 'is',
			type: 'default',
		},
		sub_category: {
			condition: 'sub_category',
			operator: 'is',
			type: 'default',
		},
		item_category: {
			condition: 'item_category',
			operator: 'is',
			type: 'default',
		},
		priority: {
			condition: 'priority',
			operator: 'is_in',
			type: 'default',
		},
		urgency: {
			condition: 'urgency',
			operator: 'is_in',
			type: 'default',
		},
		impact: {
			condition: 'impact',
			operator: 'is_in',
			type: 'default',
		},
		source: {
			condition: 'source',
			operator: 'is_in',
			type: 'default',
		},
		release_type: {
			condition: 'release_type',
			operator: 'is_in',
			type: 'default',
		},
		planned_start_date: {
			condition: 'planned_start_date',
			operator: 'is_greater_than',
			type: 'default',
		},
		planned_end_date: {
			condition: 'planned_end_date',
			operator: 'is_greater_than',
			type: 'default',
		},
		// not present in fields json
		created_at: {
			condition: 'created_at',
			operator: 'is_greater_than',
			type: 'default',
		},
		watcher_ids: {
			condition: 'watcher_ids',
			operator: 'is_in',
			type: 'default',
		},
		requester_id: {
			condition: 'requester_id',
			operator: 'is_in',
			type: 'default',
		}
	},
	task: {
		workspace_id: {
			condition: 'workspace_id',
			operator: 'is',
			type: 'default',
		},
		owner_id: {
			condition: 'owner_id',
			operator: 'is_in',
			type: 'default',
		},
		group_id: {
			condition: 'group_id',
			operator: 'is_in',
			type: 'default',
		},
		status: {
			condition: 'status',
			operator: 'is_in',
			type: 'default',
		},
		created_at: {
			condition: 'created_at',
			operator: 'is_greater_than',
			type: 'default',
		},
		due_date: {
			condition: 'due_date',
			operator: 'due_by_op',
			type: 'default'
		},
		taskable_id: {
			condition: 'taskable_id',
			operator: 'is_in',
			type: 'default',
		},
		parent_workspace_id: {
			condition: 'parent_workspace_id',
			operator: 'is',
			type: 'default',
		},
		parent_owner_id: {
			condition: 'parent_owner_id',
			operator: 'is_in',
			type: 'default',
		},
		parent_group_id: {
			condition: 'parent_group_id',
			operator: 'is_in',
			type: 'default',
		},
		parent_status_id: {
			condition: 'parent_status_id',
			operator: 'is_in',
			type: 'default',
		},
		planned_start_date: {
			condition: 'planned_start_date',
			operator: 'is_greater_than',
			type: 'default',
		},
		planned_end_date: {
			condition: 'planned_end_date',
			operator: 'is_greater_than',
			type: 'default',
		}
	},
	asset: {
		workspace_id: {
			condition: 'workspace_id',
			operator: 'is',
			type: 'default',
		},
		asset_type: {
			condition: 'asset_type',
			operator: 'is',
			type: 'default'
		},
		requester: {
			condition: 'requester',
			operator: 'is_in',
			type: 'default'
		},
		department: {
			condition: 'department',
			operator: 'is_in',
			type: 'default'
		},
		location: {
			condition: 'location',
			operator: 'is_in',
			type: 'default'
		},
		agent: {
			condition: 'agent',
			operator: 'is_in',
			type: 'default'
		},
		group: {
			condition: 'group',
			operator: 'is_in',
			type: 'default'
		},
		impact: {
			condition: 'impact',
			operator: 'is_in',
			type: 'default'
		},
		created_by: {
			condition: 'created_by',
			operator: 'is_in',
			type: 'default'
		},
		discovery_enabled: {
			condition: 'discovery_enabled',
			operator: 'is',
			type: 'default'
		}
	},
	alert: ALERT_FILTER_FIELDS,
	'onboarding-request': EMPLOYEE_JOURNEY_MODULES_DEFAULT_CONDITION_HASH,
	'offboarding-request': EMPLOYEE_JOURNEY_MODULES_DEFAULT_CONDITION_HASH,
	'journey-request': JOURNEY_REQUEST_DEFAULT_CONDITION_HASH,
	'post-incident-report': POST_INCIDENT_REPORT_DEFAULT_CONDITION_HASH,
	survey_trigger: {
		trigger_type: {
			condition: 'trigger_type',
			operator: 'is',
		},
		created_by: {
			condition: 'created_by',
			operator: 'is_in',
		},
		created_at: {
			condition: 'created_at',
			operator: 'is_greater_than',
		},
		survey_id: {
			condition: 'survey_id',
			operator: 'is_in',
		},
	},
	'journey-request-activity': JOURNEY_REQUEST_ACTIVITY_DEFAULT_CONDITION_HASH
};

const DEFAULT_FIELDS_MAP = {
	default_workspace: 'power-select-field',
	default_requester: 'auto-complete',
	default_created_by: 'auto-complete',
	default_ticket_type: 'checkbox-group',
	default_source: 'multi-select-dropdown-field',
	default_status: 'multi-select-dropdown-field',
	default_urgency: 'checkbox-group',
	default_impact: 'checkbox-group',
	default_risk: 'checkbox-group',
	default_change_type: 'checkbox-group',
	default_change_window: 'power-select-field',
	default_approval_status: 'checkbox-group',
	default_maintenance_window: 'checkbox-field',
	default_cab_meeting: 'checkbox-field',
	default_blackout_window: 'checkbox-field',
	default_itil_changes: 'checkbox-field',
	default_priority: 'checkbox-group',
	default_group: 'multi-select-dropdown-field',
	default_agent: 'multi-select-dropdown-field',
	default_department: 'multi-select-dropdown-field',
	default_asset_type: 'power-select-field',
	default_location: 'multi-select-dropdown-field',
	default_category: 'power-select-dependent-field',
	default_text_field: 'static-rich-text-field',
	custom_dropdown: 'multi-select-dropdown-field',
	custom_dropdown_single: 'power-select-field',
	nested_field: 'power-select-dependent-field',
	default_tags: 'auto-complete',
	default_due_by: 'checkbox-group',
	default_fr_due_by: 'checkbox-group',
	default_date: 'date-field',
	default_date_range: 'date-range-field',
	default_dependent_date_range: 'dependent-date-range-field',
	default_planned_start_date: 'dependent-date-range-field',
	default_planned_end_date: 'dependent-date-range-field',
	default_workload_date: 'dependent-date-range-field',
	default_date_time: 'date-time-field',
	default_known_error: 'power-select-field',
	default_status_page_incident: 'power-select-field',
	custom_lookup: 'auto-complete',
	custom_checkbox: 'power-select-field',
	custom_date: 'custom-dependent-date-range-field',
	custom_number_filter_field: 'render-component',
	tree_view_select_field: 'tree-view-select-field',
	multi_email_field: 'multi-email-field',
	default_text: 'text-field',
	default_release_type: 'checkbox-group',
	default_experience_score_level: 'checkbox-group'
};

const TASKABLE_TYPE = {
	name: 'taskable_type',
	label: 'fs.tasks.parent_type',
	hint: 'fs.tasks.parent_type_hint',
	choices: [
		{ id: '0', value: 'fs.tasks.all_parent' },
		{ id: '5', value: 'fs.modules.Ticket' },
		{ id: '7', value: 'fs.modules.problem' },
		{ id: '6', value: 'fs.modules.change' },
		{ id: '8', value: 'fs.modules.release' },
		{ id: '101', value: 'fs.modules.project_tasks'}
	]
}

const TASK_CUSTOM_FIELDS_MAP = {
	'1003': {
		type : 'dropdown_field',
		fieldType: 'power-select-field'
	},
	'1006': {
		type : 'checkbox_field',
		fieldType: 'power-select-field'
	},
	'1018': {
		type : 'date_field',
		fieldType: 'custom-dependent-date-range-field'
	}
}

const EDITABLE_TASK_CUSTOM_FIELDS_MAP = {
	//	Only dropdown fields are allowed
	'1003': TASK_CUSTOM_FIELDS_MAP['1003']
}

const TASK_PARENT_PROPERTIES = ['taskable_id', 'parent_properties', 'parent_workspace_id', 'parent_owner_id', 'parent_group_id', 'parent_status_id'];
const FORMSERV_DATE_FIELD = "1018";

const LOOKUP_FIELDS_DATA_SOURCE_SUPPORTED_MODULES = ['ticket', 'change'];

const DEPARTMENT_FIELD_NAMES = [
	'department',
	'department_id',
	'requester_department_ids'
];

const FILTER_VIEW_TYPE = {
	BASIC_FILTER: 'queryHash',
	ADVANCED_FILTER: 'advancedQueryHash'
};

const LOAD_SAMPLE_DATA_MAX_RETRY_COUNT= 4;

const USE_VIEW_NAMES_FOR_MODULES = ['journey-request'];

export {
	CONDITION_HASH_FOR_DEFAULT_FIELDS,
	MODULE_VIEW_VISIBILITY,
	DEFAULT_FIELDS,
	DEFAULT_AGENT_CHOICES,
	DEFAULT_STATUS_CHOICES,
	DEFAULT_GROUP_CHOICES,
	FIELD_NAME_ALIAS,
	FIELD_ORDER,
	COLUMN_CUSTOMIZER,
	COLUMN_CUSTOMIZER_EVENTS,
	DATE_CHOICES,
	DATE_CHOICES_ABOVE_24HRS,
	DEFAULT_FIELDS_MAP,
	AUTOCOMPLETE_FIELDS,
	MODULES_WITH_WS_AUTOCOMPLETE,
	MODULES_WITH_MULTI_WORKSPACE,
	USER_FILTER_LIMIT,
	USER_FILTER_NEW_LIMIT,
	WATCHER_FILTER_FIELDS,
	getFieldNameAlias,
	CREATED_BY_FIELD,
	TICKET_XLA_SCORE_LEVEL_DEFAULT_FIELD,
	TASKABLE_TYPE,
	TASK_CUSTOM_FIELDS_MAP,
	STATUS_CHOICES,
	TASK_PARENT_PROPERTIES,
	FORMSERV_DATE_FIELD,
	EDITABLE_TASK_CUSTOM_FIELDS_MAP,
	PCR_MODULES,
	EMPLOYEE_JOURNEY_MODULES,
	PCR_DEFAULT_VIEW_STRINGS,
	LOOKUP_FIELDS_DATA_SOURCE_SUPPORTED_MODULES,
	DEPARTMENT_FIELD_NAMES,
	IS_PROVIDED_FIELDS,
	STATUS_PAGE_INCIDENT_FILTER_FIELD,
	LOAD_SAMPLE_DATA_MAX_RETRY_COUNT,
	USE_VIEW_NAMES_FOR_MODULES,
	CLIENT_STATE_CHOICES,
	WORKSPACE_AUTOCOMPLETE_FIELDS,
	FILTER_VIEW_TYPE
};
