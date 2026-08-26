const SUNDAY = 'Sun';
const HOURS_PER_DAY = 24;
const PEOPLE_VIEW = 'people-view';
const GROUPS_VIEW = 'groups-view';
const PROJECTS_VIEW = 'projects-view';

const GANTT_STATUS_CATEGORY = [
	{
		label: 'fs.common.open',
		statusCategory: 'open'
	},
	{
		label: 'fs.common.in-progress',
		statusCategory: 'in_progress'
	},
	{
		label: 'fs.common.done',
		statusCategory: 'done'
	},
	{
		label: 'fs.workload.gantt.status_category.delayed',
		statusCategory: 'delayed'
	}
];


const GANNT_STATUS = {
	'in_progress': 'in-progress'
}

const ALLOCATION_THRESHOLD_TYPE = {
	UNDER: 'under',
	OPTIMALLY: 'optimally',
	OVER: 'over',
	NOT: 'not',
	HOLIDAY: 'holiday'
}

const PLANNING_DATE_FIELDS = ['planned_start_date', 'planned_end_date'];
const PLANNING_FIELDS = [...PLANNING_DATE_FIELDS, 'planned_effort'];

const MANAGE_ASSIGNMENT = {
	API_PATH: {
		METRICS: 'workload/users/{userId}/assignment-metrics',
		task_list: 'tasks/filtered-index',
		project_task_list: 'freshrelease/settings/filter_issues',
		change_list: 'changes/filtered_index',
		release_list: 'releases/filtered_index',
		ember_ticket_list: 'tickets',
		ticket_list: 'tickets/filtered_index',
		problem_list: 'problems/filtered_index',
		filter_projects: 'freshrelease/settings/filter_projects?placeholder[query]=',
		suggest_statuses: 'freshrelease/settings/suggest-statuses?q=',
		suggest_priorities: 'freshrelease/settings/suggest-priorities?q='
	},
	STATUS: {
		ALL: 'all',
		UNPLANNED: 'unplanned',
		PLANNED: 'planned',
		OVERDUE: 'overdue',
		DUE_TODAY: 'due_today'
	},
	TYPE: {
		UNASSIGNED: 'unassigned'
	}
}

const RESOLVED_STATES = [
	'Resolved',
	'Closed',
	'Completed'
]

const PAGE_SIZE = 30;

const SORT_ORDER = {
	ASC: 'asc',
	DESC: 'desc'
}

const DELIMITER = {
	DOT: '•',
	HYPHEN: '—'
}

const ENTITY_TYPE = {
	TICKET: 'ticket',
	PROBLEM: 'problem',
	CHANGE: 'change',
	RELEASE: 'release',
	IT_TASK: 'task',
	PROJECT_TASK: 'project_task'
}

const ENTITY_TYPE_ICON = {
	ticket: 'tickets',
	problem: 'problems',
	change: 'changes',
	release: 'releases',
	task: 'it-task',
	project_task: 'project-task',
	issue: 'project-task'
}

const FILTER_OPERATORS = {
	IS: 'is',
	IS_IN: 'is_in',
	IS_GREATER_THAN: 'is_greater_than',
	IS_IN_THE_RANGE: 'is_in_the_range'
}

const UNRESOLVED_STATUS_ID = {
	TICKET: '0',
	PROJECT_TASK: '-101',
	PCR: '-101'
}

const PROJECT_TASK_ME_USER_ID = -1;
const UNASSIGNED_USER_ID = {
	TPCR: '-1',
	PROJECT_TASK: '-999'
}

const END_DATE_STATUS = {
	OVERDUE: {
		TPCR: 'overdue',
		PROJECT_TASK: '-9999'
	},
	DUE_TODAY: {
		TPCR: 'today',
		PROJECT_TASK: '1'
	}
}

const WLM_FORM_PROPERTIES = {
	planProperties: ['planned_start_date', 'planned_end_date', 'planned_effort'],
	change: {
		details: ['workspace_id', 'status', 'priority', 'impact', 'risk']
	},
	problem: {
		details: ['workspace_id', 'status', 'priority', 'type', 'impact', 'due_by']
	},
	release: {
		details: ['workspace_id', 'status', 'priority']
	},
	task: {
		details: ['workspace_id', 'status', 'due_date']
	},
	ticket: {
		details: ['workspace_id', 'status', 'priority', 'ticket_type', 'due_by']
	},
	project_task: {
		planProperties: ['start_date', 'due_by', 'effort'],
		details: ['owner', 'priority', 'status']
	}

}

const DATE_FORMAT = {
	MANAGE_ASSIGNMENT_CARD: 'DD MMM, YYYY hh:mm A',
	TIMEZONE_CONFLICT_FORMAT: 'MM-DD-YYYY, hh:mm A'
}

const FILTER_NAME = 'wlm';
const ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS = {
	effort_view: 'item_assigned',
	page: 1,
	per_page: 30,
	filter: PEOPLE_VIEW,
	group_ids: null,
	user_ids: null,
	project_ids: null
}

const ALLOCATION_STATUS_TYPE = {
	NO_ALLOCATION: '0',
	OVER_ALLOCATION: '1',
	OPTIMAL_ALLOCATION: '2',
	UNDER_ALLOCATION: '3',
};

const SUMMARY_VALUE = {
	HOUR: 'hour',
	PERCENTAGE: 'percent',
	ITEM_ASSIGNED: 'item_assigned',
	AVAILABLE_HOURS: 'available_hours',
	AVAILABLE_HOURS_PERCENT: 'available_hours_percent'
}

const EFFORT_PER_DAY_QUERY = {
	'all': { include: 'effort_per_day' },
	'unplanned': { include: 'effort_per_day', planned: false },
	'planned': { include: 'effort_per_day', planned: true }
}
const API_URLS = {
	WORKLOAD_ALLOCATION: 'workload/allocations',
	WORKLOAD_ENTITIES: 'workload/entity-metrics',
	AGENT_GROUPS: 'groups?filter=my_agent_groups',
	[PEOPLE_VIEW]: '/itil/members'
};

const FILTER_API_URLS = {
	'projects-view': '/itil/members/filter-by-projects',
	'people-view': '/itil/members/suggest',
	'groups-view': '/itil/members/filter-by-groups',
	'projects_suggest': 'freshrelease/settings/suggest-my-projects?placeholder[query]=',
	'project-filter': 'freshrelease/settings/filter_projects?'
}

const GANTT_API_URLS = {
	'problem': 'problems',
	'change': 'changes',
	'ticket': 'tickets',
	'release': 'releases',
	'task': 'tasks',
	'project_task': 'project-tasks'
}

const AGENT_ASSIGN_ONLY_MODULES = [ENTITY_TYPE.CHANGE, ENTITY_TYPE.PROBLEM, ENTITY_TYPE.RELEASE, ENTITY_TYPE.PROJECT_TASK];

const BULK_ASSIGN_ENDPOINTS = {
	'reporters_suggest': 'freshrelease/settings/suggest_reporters?q=',
	[ENTITY_TYPE.PROJECT_TASK]: 'freshrelease/settings/assign_multiple',
	[ENTITY_TYPE.CHANGE]: '/itil/changes/multiple/assign.json?wlm=true',
	[ENTITY_TYPE.PROBLEM]: '/itil/problems/multiple/assign.json?wlm=true',
	[ENTITY_TYPE.RELEASE]: '/itil/releases/multiple/assign.json?wlm=true',
	[ENTITY_TYPE.IT_TASK]: 'tasks/update_multiple'
}

const PICK_UP_MAPPING = {
	[ENTITY_TYPE.TICKET]: 'tickets/pick_up',
	[ENTITY_TYPE.CHANGE]: '/itil/changes/multiple/pick_changes.json?wlm=true',
	[ENTITY_TYPE.PROBLEM]: '/itil/problems/multiple/pick_problems.json?wlm=true',
	[ENTITY_TYPE.RELEASE]: '/itil/releases/multiple/pick_releases.json?wlm=true',
	[ENTITY_TYPE.PROJECT_TASK]: 'freshrelease/settings/assign_multiple',
	[ENTITY_TYPE.IT_TASK]: 'tasks/update_multiple'
}

const BULK_ASSIGN_ERROR_MAPPING = {
	group: 'fs.tickets.errors.mandatory_group_field',
	agent: 'fs.tickets.errors.mandatory_agent_field',
	agent_id: 'fs.tickets.errors.invalid_agent',
	group_id: 'fs.tickets.errors.invalid_group',
	agent_group: 'fs.tickets.errors.invalid_agent_group'
}

const WLM_DATE_FORMATS = {
	day: 'DD',
	month: 'MMMM',
	dayName: 'ddd',
	date: 'YYYY-MM-DD',
	infoDate: 'DD MMM, YYYY hh:mm A',
	schedulerHeader: 'MMM DD, YYYY',
	dateTime: 'YYYY-MM-DD hh:mm',
	fullDateTime: 'YYYY/MM/DD hh:mm A'
}


// regex to validate effort field, supports: 1h 2m, 1h, 1.5h, 30m, 1.5
const PLANNED_EFFORT_REGEX = /^(([0-9]\d*(\.\d+)?)|([0-9]\d*[h]\s[0-9]\d*[m])|([0-9]\d*(\.\d+)?[h])|[0-9]\d*[m]|(^$))$/;

const PLANNED_DATE_FIELDS = {
	choices: [
		{ id: '-1', label: 'fs.common.any' },
		{ id: 'today', label: 'fs.common.date.today' },
		{ id: 'yesterday', label: 'fs.common.date.yesterday' },
		{ id: 'week', label: 'fs.common.date.this_week' },
		{ id: 'month', label: 'fs.common.date.this_month' },
		{ id: 'two_months', label: 'fs.common.date.last_two_months' },
		{ id: 'six_months', label: 'fs.common.date.last_six_months' }
	]
}

const AGENT_KEY_MAPPING = {
	'ticket': 'responderId',
	'problem': 'agentId',
	'change': 'agentId',
	'release': 'agentId',
	'task': 'ownerId',
	'project_task': 'ownerId'
}

const WLM_UPDATE_ISSUE_MAPPING = {
	'entity_id': 'id',
	'owner_id': 'fsOwnerId',
	'effort': 'effortInMinutes',
	'start_date': 'startDate',
	'end_date': 'dueBy',
	'updated_at': 'updatedAt'
}

const WLM_UPDATE_ISSUE_MAPPING_WITHOUT_TRANSFORM = {
	'entity_id': 'id',
	'owner_id': 'fs_owner_id',
	'effort': 'effort_in_minutes',
	'start_date': 'start_date',
	'end_date': 'due_by',
	'updated_at': 'updated_at'
}

const WLM_UPDATE_ISSUE_FIXED_MAPPING = {
	'state': 'sprintable',
	'event_type': 'issue_update'
}

const DATE_FIELD_MAPPING = {
	'planned_start_date': 'plannedStartDate',
	'start_date': 'startDate',
	'planned_end_date': 'plannedEndDate',
	'due_by': 'dueBy',
	'due_date': 'dueDate'
}

const GROUP_AGENT_MAPPING = {
	default: {
		'groupId': 'group_id',
		'agentId': 'responder_id',
		'responderId': 'responder_id'
	},
	task: {
		'agentId': 'owner_id'
	}
}


const AGENT_MAPPING = {
	release: {
		agentId: 'agentId',
		groupId: 'groupId'
	},
	ticket: {
		agentId: 'responderId',
		groupId: 'groupId'
	},
	task: {
		agentId: 'ownerId',
		groupId: 'groupId'
	},
	change: {
		agentId: 'agentId',
		groupId: 'groupId'
	},
	problem: {
		agentId: 'agentId',
		groupId: 'groupId'
	}
};

const WORKLOAD_FIELDS = {
	default_workspace: 'power-select-field',
	default_planned_start_date: 'date-time-field',
	default_planned_end_date: 'date-time-field',
	default_planned_effort: 'text-field',
	default_risk: 'power-select-field',
	default_impact: 'power-select-field'
}

const DATE_BANNER_LABEL_MAPPING = {
	start_date: 'fs.workload.assignment.planned_start_date_timezone',
	planned_start_date: 'fs.workload.assignment.planned_start_date_timezone',
	planned_end_date: 'fs.workload.assignment.planned_end_date_timezone',
	due_by: 'fs.workload.assignment.due_date_timezone',
	due_date: 'fs.workload.assignment.due_date_timezone'
}

const FORM_AGENT_GROUP_VALUES = {
	agent: ['agentId', 'ownerId', 'responderId', 'agent.id'],
	group: ['groupId', 'group.id']
};

const ENTITY_TYPE_MAPPING = {
	'task': 'task',
	'change': 'changes',
	'problem': 'problems',
	'release': 'releases',
	'ticket': 'tickets',
	'project_task': 'issues'
}


const ENTITY_LABEL_MAPPING = {
	'task': 'fs.modules.task',
	'change': 'fs.modules.change',
	'problem': 'fs.modules.problem',
	'release': 'fs.modules.release',
	'ticket': 'fs.modules.ticket',
	'project_task': 'freshrelease.task_v3'
}
const ISSUE_FORM_MAPPING = {
	owner: 'ownerId',
	priority: 'priorityId',
	epic: 'epicId',
	release: 'releaseId',
	sprint: 'sprintId'
}

const FILTER_PROJECT_HASH = {
	id: {
		condition: 'id',
		operator: 'is_in'
	},
	'project_configuration.status_id': {
		condition: 'project_configuration.status_id',
		operator: 'is_in'
	}
}

const DEFAULT_WORK_TYPE = {
	condition: 'work_type',
	operator: 'is_in',
	type: 'default',
	value: []
};

const DEFAULT_ENTITY_OPTIONS = ['item_assigned', 'percent', 'hour'];

const FILTER_QUERY_HASH = [
	{
		condition: 'planned',
		operator: 'is_in',
		type: 'default',
		value: ['true', 'false']
	},
	{ ...DEFAULT_WORK_TYPE }
]

const ASSINGED_SLIDER_QUERY_HASH = {
	planned: [
		{
			condition: 'planned',
			operator: 'is_in',
			type: 'default',
			value: ['true']
		},
		{ ...DEFAULT_WORK_TYPE }
	],
	unplanned: [
		{
			condition: 'planned',
			operator: 'is_in',
			type: 'default',
			value: ['false']
		},
		{ ...DEFAULT_WORK_TYPE }
	],
	delayed: [
		...FILTER_QUERY_HASH,
		{
			condition: 'state',
			operator: 'is_in',
			type: 'default',
			value: ['overdue']
		}
	]
}


const ACTIVE_PROJECT_STATUS = '1,2';


const FILTER_UNIQUE_KEY = {
	task_status: 'status',
	project_status: 'status_id',
	project_priority: 'priority_id'
}

const PROJECT_FILTER_KEYS = ['project_id', 'project_status', 'project_priority'];
const WORKSPACE_PRIVILEGES = ['manage_tickets', 'view_changes', 'view_releases', 'view_problems'];

const DEFAULT_SORT_OPTIONS = ['created_at', 'updated_at', 'planned_start_date', 'planned_end_date', 'priority', 'status'];
const PROJECT_SORT_OPTIONS = ['created_at', 'updated_at', 'planned_start_date', 'planned_end_date', 'priority_id', 'status_id'];
const TASK_SORT_OPTIONS = ['created_at', 'updated_at', 'planned_start_date', 'planned_end_date', 'status'];
const DEFAULT_MULTI_SORT_OPTIONS = ['created_at', 'updated_at', 'planned_start_date', 'planned_end_date'];
const DUE_BY_SORT = 'due_by';
const TASK_DUE_BY_SORT = 'due_date';

const DRAG_USER_MAPPING = {
	ticket: 'responder_id',
	task: 'owner_id',
	problem: 'agent_id',
	release: 'agent_id',
	change: 'agent_id'
}

const COMMON_FIELD_NAMES = [
	{ fieldName: 'planned', fieldType: 'checkbox-group' },
	{ fieldName: 'state', fieldType: 'checkbox-group' },
	{ fieldName: 'work_type', fieldType: 'custom_dropdown' },
	{ fieldName: 'task_status', fieldType: 'custom_multi_select_dropdown' },
	{ fieldName: 'project_id', fieldType: 'custom_lookup' },
	{ fieldName: 'project_status', fieldType: 'custom_lookup' },
	{ fieldName: 'project_priority', fieldType: 'custom_lookup' },
	{ fieldName: 'group_id', fieldType: 'power-select-field' },
	{ fieldName: 'workspace_id', fieldType: 'power-select-field' }
];

const FILTER_FIELDS = { default: ['status', 'priority', 'workspace_id'], ticket: ['status', 'due_by', 'priority', 'workspace_id'] };
const UNASSIGNED_FILTER_FIELDS = { default: ['status', 'priority', 'group', 'workspace_id'], ticket: ['status', 'due_by', 'priority', 'group', 'workspace_id'] };
const STATE_FILTER_QUERY = { 'condition': 'status', 'operator': 'is_in', 'value': '0' }
export const taskFormFields = (intl, currentAccount, getStatusOptions) => {
	let fields = [
		{ name: 'planned_start_date', label: intl.t('fs.common.planned_start_date'), choices: [] },
		{ name: 'planned_end_date', label: intl.t('fs.common.planned_end_date'), choices: [] },
		{ name: 'planned_effort', choices: [] },
		{ name: 'status', label: intl.t('fs.common.status'),
			choices: getStatusOptions(intl).map(status => { return { ...status, value: status.name } }),
			optionsComponent: 'ui-components/dropdown/options-component/choice-options-info',
			selectedItemComponent: "ui-components/dropdown/options-component/choice-deletion-info"
		},
		{ name: 'due_date', choices: [], label: intl.t('fs.common.modules.tasks.due_date') }
	];
	if (currentAccount.isMultiWorkspaceMode) {
		return [{ name: 'workspace_id', choices: [], label: intl.t('fs.common.workspace') }, ...fields];
	}
	return fields;
}

export const projectFormFields = (intl) => {
	return [
		{
			name: 'start_date', choices: [], label: intl.t('fs.workload.sort_options.planned_start_date')
		},
		{
			name: 'due_by', choices: [], label: intl.t('fs.workload.sort_options.planned_end_date')
		},
		{
			name: 'effort', choices: []
		}
	]
}

const PROJECT_FILTER_FIELDS = [{
	name: 'project_id',
	label: 'fs.projects.title',
	fieldType: 'custom_lookup',
	renderInPlace: true
},
{
	name: 'project_status',
	label: 'fs.common.status',
	fieldType: 'custom_lookup',
	renderInPlace: true
},
{
	name: 'project_priority',
	label: 'fs.common.priority',
	fieldType: 'custom_lookup',
	renderInPlace: true
}]

export const getWorkloadFilterTypes = (intl) => {
	return {
		work_type: {
			position: 1,
			inputType: 'multi-select-dropdown-field',
			optionValuePath: 'value',
			optionLabelPath: 'label',
			placeholder: intl.t('fs.workload.assignment.work_type_placeholder'),
			fieldOptions: { 'allowClear': false },
			renderInPlace: true,
		},
		project_id: {
			position: 2,
			inputType: 'auto-complete',
			placeholder: intl.t('freshrelease.select_project'),
			link: '/api/_/freshrelease/settings/filter_projects',
			optionTargetPath: 'projects',
			optionLabelPath: 'name',
			optionValuePath: '',
			fieldOptions: {
				multiple: true,
				optionQueryPath: 'wlm=true&placeholder[query]'
			},
			renderInPlace: true,
		},
		planned: {
			position: 3
		},
		state: {
			position: 4
		},
		priority: {
			inputType: 'multi-select-dropdown-field',
			fieldOptions: { 'allowClear': true },
			renderInPlace: true,
			placeholder: intl.t('fs.common.select_priority'),
			position: 5
		},
		project_priority: {
			position: 5,
			inputType: 'auto-complete',
			placeholder: intl.t('freshrelease.search_priority'),
			link: '/api/_/freshrelease/settings/suggest-priorities',
			optionTargetPath: 'priorities',
			optionValuePath: '',
			optionLabelPath: 'label',
			fieldOptions: {
				multiple: true
			},
			renderInPlace: true,
		},
		task_status: {
			position: 6,
			inputType: 'multi-select-dropdown-field',
			optionValuePath: 'id',
			optionLabelPath: 'name',
			placeholder: intl.t('fs.common.placeholders.status'),
			fieldOptions: { 'allowClear': false },
			renderInPlace: true,
		},
		status: {
			position: 6,
			inputType: 'multi-select-dropdown-field',
			placeholder: intl.t('fs.common.placeholders.status'),
			fieldOptions: { 'allowClear': true },
			renderInPlace: true
		},
		project_status: {
			position: 6,
			inputType: 'auto-complete',
			placeholder: intl.t('freshrelease.search_status'),
			link: '/api/_/freshrelease/settings/suggest-statuses',
			optionTargetPath: 'statuses',
			optionLabelPath: 'label',
			optionValuePath: '',
			fieldOptions: {
				multiple: true
			},
			renderInPlace: true,
		},
		due_by: {
			position: 7
		},
		group_id: {
			position: 8,
			label: intl.t('fs.workload.unassigned_items.agent_group')
		},
	};
}

export const entityLabelTranslation = (module, intl) => {
	return intl.t(ENTITY_LABEL_MAPPING[module]);
}

export const getTaskFilterFields = (getStatusOptions, intl) => {
	let statuses = getStatusOptions(intl);
	statuses.push({ id: 0, name: intl.t('fs.common.all_unresolved') })
	return [{
		name: 'task_status',
		label: 'fs.common.status',
		choices: statuses,
		defaultField: true,
		fieldType: 'custom_dropdown',
		translated: true,
		optionLabelPath: 'label',
		optionValuePath: 'value'
	},
	{
		name: 'group',
		label: 'fs.common.group',
		defaultField: true,
		fieldType: 'default_group',
		choices: [],
		translated: true,
		optionLabelPath: 'value',
		optionValuePath: 'id'
	}]
}

export {
	GANTT_STATUS_CATEGORY,
	ALLOCATION_THRESHOLD_TYPE,
	MANAGE_ASSIGNMENT,
	SORT_ORDER,
	ENTITY_TYPE,
	DELIMITER,
	ENTITY_TYPE_ICON,
	FILTER_OPERATORS,
	PAGE_SIZE,
	UNRESOLVED_STATUS_ID,
	END_DATE_STATUS,
	DATE_FORMAT,
	FILTER_NAME,
	PLANNED_DATE_FIELDS,
	PLANNED_EFFORT_REGEX,
	PLANNING_FIELDS,
	PLANNING_DATE_FIELDS,
	ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS,
	PEOPLE_VIEW,
	GROUPS_VIEW,
	PROJECTS_VIEW,
	API_URLS,
	FILTER_API_URLS,
	ALLOCATION_STATUS_TYPE,
	SUMMARY_VALUE,
	GANTT_API_URLS,
	GANNT_STATUS,
	WLM_DATE_FORMATS,
	UNASSIGNED_USER_ID,
	AGENT_KEY_MAPPING,
	RESOLVED_STATES,
	DATE_FIELD_MAPPING,
	WORKLOAD_FIELDS,
	AGENT_MAPPING,
	GROUP_AGENT_MAPPING,
	DATE_BANNER_LABEL_MAPPING,
	WLM_FORM_PROPERTIES,
	ENTITY_TYPE_MAPPING,
	EFFORT_PER_DAY_QUERY,
	ISSUE_FORM_MAPPING,
	WLM_UPDATE_ISSUE_MAPPING,
	FORM_AGENT_GROUP_VALUES,
	WLM_UPDATE_ISSUE_FIXED_MAPPING,
	FILTER_PROJECT_HASH,
	ACTIVE_PROJECT_STATUS,
	COMMON_FIELD_NAMES,
	FILTER_QUERY_HASH,
	FILTER_FIELDS,
	FILTER_UNIQUE_KEY,
	PROJECT_FILTER_KEYS,
	DEFAULT_SORT_OPTIONS,
	TASK_SORT_OPTIONS,
	UNASSIGNED_FILTER_FIELDS,
	DEFAULT_MULTI_SORT_OPTIONS,
	STATE_FILTER_QUERY,
	TASK_DUE_BY_SORT,
	PROJECT_SORT_OPTIONS,
	PROJECT_FILTER_FIELDS,
	WORKSPACE_PRIVILEGES,
	DUE_BY_SORT,
	SUNDAY,
	DRAG_USER_MAPPING,
	DEFAULT_ENTITY_OPTIONS,
	ASSINGED_SLIDER_QUERY_HASH,
	HOURS_PER_DAY,
	AGENT_ASSIGN_ONLY_MODULES,
	BULK_ASSIGN_ENDPOINTS,
	BULK_ASSIGN_ERROR_MAPPING,
	PROJECT_TASK_ME_USER_ID,
	WLM_UPDATE_ISSUE_MAPPING_WITHOUT_TRANSFORM,
	PICK_UP_MAPPING
}
