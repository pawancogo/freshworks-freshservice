import { COLORS } from 'freshservice/constants/common/colors';

const MIGRATION_STATUS_CONSTANTS = {
	1: 'SCHEDULED',
	2: 'IN_PROGRESS',
	3: 'SUCCESS',
	4: 'FAILED',
};

const PROGRESS_BAR_OPTIONS = {
	strokeWidth: 6,
	animation: true,
	backgroundColor: COLORS.LIGHTER_GREY,
	progressColour: COLORS.GREEN2,
	overflowColour: COLORS.VIVID_RED,
};

const CONDITION_OPERATORS = {
	choicelist: [
		{
			text: 'is',
			value: 'is',
		},
		{
			text: 'includes',
			value: 'is_in',
		},
	],
	date: [
		{
			text: 'is_in_the_range',
			value: 'is_greater_than',
		},
	],
	checkbox: [
		{
			text: 'is',
			value: 'is',
		},
	],
};

const SYNC_HISTORY_LABEL_MAPS = {
	1: {
		value: 'fs.dashboard.announcements.scheduled',
		type: 'warning',
	},
	2: {
		value: 'fs.common.in_progress',
		type: 'info',
	},
	3: {
		value: 'fs.common.modules.tasks.status_3',
		type: 'success',
	},
	4: {
		value: 'fs.form.attachfile.failed',
		type: 'error',
	},
};

const SYNC_PAGE_MAPPING_TICKETS = {
	IN_PROGRESS: {
		img: '/a/assets/images/module-workspaces/coupon.svg',
		heading: 'fs.workspaces.migrate.status_tab.tickets.header.in_progress',
		body: 'fs.workspaces.migrate.status_tab.tickets.body.in_progress',
		hasFooter: false,
	},
	FAILED: {
		img: '/a/assets/images/module-workspaces/coupon-dead.svg',
		heading: 'fs.applications.list.SAM_list_ajax_error',
		body: 'fs.workspaces.migrate.status_tab.tickets.body.failed',
		hasFooter: true,
		footer: 'fs.workspaces.migrate.status_tab.tickets.footer.back_to_migrate',
	},
	SUCCESS: {
		img: '/a/assets/images/module-workspaces/coupon-happy.svg',
		heading: 'fs.workspaces.migrate.status_tab.tickets.header.success',
		body: 'fs.workspaces.migrate.status_tab.tickets.body.success',
		hasFooter: true,
		footer: 'fs.workspaces.migrate.status_tab.tickets.footer.migrate_more',
	},
};

// copy will change in future
const SYNC_PAGE_MAPPING_TASK = {
	IN_PROGRESS: {
		img: '/a/assets/images/module-workspaces/coupon.svg',
		heading: 'fs.workspaces.migrate.status_tab.tasks.header.in_progress',
		body: 'fs.workspaces.migrate.status_tab.tasks.body.in_progress',
		hasFooter: false,
	},
	FAILED: {
		img: '/a/assets/images/module-workspaces/coupon-dead.svg',
		heading: 'fs.applications.list.SAM_list_ajax_error',
		body: 'fs.workspaces.migrate.status_tab.tasks.body.failed',
		hasFooter: true,
		footer: 'fs.workspaces.migrate.status_tab.tasks.footer.back_to_migrate',
	},
	SUCCESS: {
		img: '/a/assets/images/module-workspaces/coupon-happy.svg',
		heading: 'fs.workspaces.migrate.status_tab.tasks.header.success',
		body: 'fs.workspaces.migrate.status_tab.tasks.body.success',
		hasFooter: true,
		footer: 'fs.workspaces.migrate.status_tab.tasks.footer.migrate_more',
	},
};

const TABS = [
	{
		label: 'fs.workspaces.migrate.tabs.map_agent_groups',
	},
	{
		label: 'fs.workspaces.migrate.tabs.set_conditions',
	},
	{
		label: 'fs.workspaces.migrate.tabs.moved_tickets_history',
	},
];

const IT_WS_TEMPLATE_TYPE = 'it';
const GLOBAL_WS_TEMPLATE_TYPE = 'global';
const PRIMARY_WORKSPACE_ID = 2;
const MIGRATION_STATUS_POLL_TIME = 1000 * 60 * 5;
const MAX_MIGRATE_LIMIT = 10000;

const FIELD_NAMES = {
	WORKSPACE_ID: 'workspace_id',
	STATUS: 'status',
	CREATED_AT: 'created_at',
	TAGS: 'tags',
	RESPONDER_ID: 'responder_id',
	DEPARTMENT_ID: 'department_id',
	REQUESTER_ID: 'requester_id',
	TICKET_TYPE: 'ticket_type',
	MAJOR_INCIDENT_TYPE: 'major_incident_type',
	GROUP_ID: 'group_id',
	OWNER_ID: 'owner_id',
	PARENT_TYPE: 'taskable_type',
};

const TABLE_HEADERS = [
	{
		id: 'type',
		name: 'type',
		position: 1,
		label: 'fs.common.type',
		key: 'type',
		selected: true,
		default: true,
	},
	{
		id: 'target',
		name: 'target',
		position: 2,
		label: 'fs.common.target_workspace',
		key: 'target',
		selected: true,
		default: true,
		htmlFormatting: true,
	},
	{
		id: 'created_by',
		name: 'created_by',
		position: 3,
		label: 'fs.common.moved_by',
		key: 'created_by',
		selected: true,
		default: false,
	},
	{
		id: 'created',
		name: 'created',
		position: 4,
		label: 'fs.common.moved_on',
		key: 'created',
		selected: true,
		default: false,
	},
	{
		id: 'formatted_moved_count',
		name: 'formatted_moved_count',
		position: 5,
		label: 'fs.workspaces.migrate.sync_history.no_moved',
		key: 'formatted_moved_count',
		selected: true,
		default: false,
	},
	{
		id: 'filters_used',
		name: 'filters_used',
		position: 6,
		label: 'fs.common.filters_used',
		key: 'filters_used',
		selected: true,
		default: false,
	},
	{
		id: 'migration_status_meta',
		name: 'migration_status_meta',
		position: 7,
		label: 'fs.workspaces.migrate.sync_history.migration_status',
		key: 'migration_status_meta',
		selected: true,
		default: false,
	},
	{
		id: 'url',
		name: 'url',
		position: 8,
		label: 'fs.workspaces.migrate.sync_history.tickets_migration_report',
		key: 'url',
		selected: true,
		default: false,
	},
];

const MOVE_TICKETS = 'move_tickets';
const MOVE_TASKS = 'move_tasks';

const MOVE_ITEM_OPTIONS = [
	{
		label:
			'fs.workspaces.migrate.final_migration_confirmation.initiate_migration',
		value: MOVE_TICKETS,
	},
	{
		label: 'fs.workspaces.migrate.move_tasks.heading',
		value: MOVE_TASKS,
	},
];

const FIELDS_DEPENDING_ON_WORKSPACE = ['tags'];
// filter_fields API is sending these now
const INVISIBLE_FIELDS = ['hidden', 'html_paragraph'];

const VALIDATION_ERROR_CODES = {
	INVALID_VALUE: 'invalid_value',
	WORKSPACE_DATA_MIGRATION_IN_PROGRESS : 'workspace_data_migration_in_progress',
	WORKSPACE_DATA_MIGRATION_BLOCKED :   'workspace_data_migration_blocked'
}

export {
	MIGRATION_STATUS_CONSTANTS,
	CONDITION_OPERATORS,
	SYNC_HISTORY_LABEL_MAPS,
	SYNC_PAGE_MAPPING_TICKETS,
	SYNC_PAGE_MAPPING_TASK,
	TABS,
	IT_WS_TEMPLATE_TYPE,
	GLOBAL_WS_TEMPLATE_TYPE,
	PRIMARY_WORKSPACE_ID,
	MIGRATION_STATUS_POLL_TIME,
	PROGRESS_BAR_OPTIONS,
	MAX_MIGRATE_LIMIT,
	FIELD_NAMES,
	TABLE_HEADERS,
	MOVE_TICKETS,
	MOVE_TASKS,
	MOVE_ITEM_OPTIONS,
	FIELDS_DEPENDING_ON_WORKSPACE,
	VALIDATION_ERROR_CODES,
	INVISIBLE_FIELDS
};
