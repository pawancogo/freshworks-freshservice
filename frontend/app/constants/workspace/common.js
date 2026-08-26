const WORKSPACE_ERROR_CODES = {
	DUPLICATE_VALUE: 'duplicate_value'
}

const TOAST_MESSAGES = {
	NAME_TAKEN: 'fs.workspaces.name_already_taken',
	GENERIC_ERROR: 'fs.errors.something_went_wrong',
	UPDATE_SUCCESS: 'fs.workspaces.update_success'
}

const WORKSPACE_FIELDS = {
	NAME: 'name'
}

const WORKSPACE_TEMPLATES_LIST = [
	{
		name: 'it',
		image: '/a/assets/images/module-workspaces/it.svg'
	},
	{
		name: 'hr',
		image: '/a/assets/images/module-workspaces/hr.svg'
	},
	{
		name: 'finance',
		image: '/a/assets/images/module-workspaces/finance.svg'
	},
	{
		name: 'facilities',
		image: '/a/assets/images/module-workspaces/facilities.svg'
	},
	{
		name: 'legal',
		image: '/a/assets/images/module-workspaces/legal.svg'
	},
	{
		name: 'all_purpose',
		image: '/a/assets/images/module-workspaces/all_purpose.svg'
	}
];

const WORKSPACE_FORM = {
	name       : 'edit-workspace',
	formOptions: { class: 'ember-form' },
	fields     : [
		{
			name        : 'name',
			label       : 'fs.workspaces.workspace_name',
			inputType   : 'text-field',
			editable    : true,
			required    : true,
			autocomplete: 'off'
		},
		{
			name     : 'description',
			label    : 'fs.common.description',
			inputType: 'textarea-field',
			placeholder: 'fs.common.enter_description',
			editable : true,
			maxlength: 255
		}
	]
}

const GLOBAL_WORKSPACE_DISPLAY_ID = 1;

const PRIMARY_WORKSPACE_DISPLAY_ID = 2;

const GLOBAL_WORKSPACE_TEMPLATE_TYPE = 'global';

const WORKSPACE_MANAGER_ROLES = {
	it_agent: ['IT Supervisor', 'Workspace Admin'], 
	business_agent: ['Business Team Supervisor', 'Workspace Admin']
};

const WORKSPACE_STATES = { DRAFT: 'draft', ACTIVE: 'active', ARCHIVED: 'archived', INACTIVE: 'inactive' };

const GROWTHPLAN = ['Starter', 'Growth', 'Blossom', 'Garden', 'BlossomFeb2018', 'GardenFeb2018', 'BusinessTeamPro'];

const API_URLS = {
	WORKSPACE_DATA_URL: 'workspaces/meta',
	USERS_WORKSPCE_URL: `users/{userId}/workspaces`,
	REMOVE_AGENT_URL: `agents/{userId}/unmap_workspace`,
	GET_AGENT_GROUPS_ROLES_URL: `agents/{userId}/get_user_roles_with_scope_of_workspace?workspace_id={workspaceId}`,
	AGENT_BULK_ADD_UPDATE_URL: 'agents/map_groups_and_roles_workspace_bulk_update',
	GET_WORKSPACE_AGENTS_URL: `workspaces/{workspaceId}/agents`,
	SEARCH_REQUESTER_URL: `search/autocomplete/requesters?q=%@&qf=name&exclude_system_user=true&include_license_type=true`,
	CONVERT_TO_RESTRICTED: `workspaces/{workspaceId}/convert_to_restricted`,
	CONVERT_TO_UN_RESTRICTED: `workspaces/{workspaceId}/convert_to_non_restricted`,
	SEND_REMINDER: `workspaces/{workspaceId}/approval_reminder`,
	CANCEL_APPROVAL: `workspaces/{workspaceId}/approval_cancel`,
	WORKSPACE_URL: 	`workspaces/{workspaceId}`,
	WORKSPACES_SIGNUP: 'workspaces/signup',
	GET_LIST_OF_ELEVATED_BLOCKED_PERMISSION: 'agents/{userId}/get_list_of_elevated_and_blocked_permission',
	FILTER_COMPONENT_SOURCE: `ws/{workspaceId}/{module}/filter_fields`,
	WORKSPACE_DATA_MIGRATION: 'workspaces/data-migration',
	WORKSPACE_MIGRATION_HISTORY: 'workspaces/data-migration/ticket',
	DATA_MIGRATION_PRE_VALIDATION: 'workspaces/data-migration/ticket/validate',
	DATA_MIGRATION_STATUS: 'workspaces/data-migration/status',
	FILTER_CONDITION: 'workspaces/data-migration/{module}/filter-condition'
}

const IMAGE_CROP_OPTIONS = {
	aspectRatio: 1,
	viewMode: 2,
	zoomable: false,
	zoomOnWheel: false,
	zoomOnTouch: false
}

const WORKSPACE_ICONS = [
	{ name: 'ws-icon-1', id: 'icon-1' },
	{ name: 'ws-icon-2', id: 'icon-2' },
	{ name: 'ws-icon-3', id: 'icon-3' },
	{ name: 'ws-icon-4', id: 'icon-4' },
	{ name: 'ws-icon-5', id: 'icon-5' },
	{ name: 'ws-icon-6', id: 'icon-6' },
	{ name: 'ws-icon-7', id: 'icon-7' },
	{ name: 'ws-icon-8', id: 'icon-8' }
]

const IMAGE_FILE_SIZE_MAX_IN_MB = 1;

const REQUEST_INTERVAL_MS = 5 * 60 * 1000;

const WORKSPACE_LOGO_URL = {
	it: 'ws-icon-2',
	hr: 'ws-icon-7',
	facilities: 'ws-icon-3',
	legal: 'ws-icon-8',
	finance: 'ws-icon-4'
}

const TEMPLATE_TYPES = {
	it: 'it',
	hr: 'hr',
	blank_template: 'blank_template'
};

const LICENCE_TYPES = {
	business_agent: 'business_agent',
	it_agent: 'it_agent',
	occasional: 'occasional'
};

const ROLE_TYPES = {
	default: 0,
	admin: 1,
	data: 2,
}

const ROLE_SCOPES = {
    0: "entire_helpdesk",
    1: "member_groups",
    2: "specified_groups",
    3: "assigned_items"
}

const GROUP_SCOPES = [
	"member_groups",
	"specified_groups"
]

const GROUPS_SCOPE_ID = 2;

const MAX_GROUPS_TO_SHOW = 4;
const MAX_ROLES_TO_SHOW = 4;
const MAX_BULK_AGENTS = 5;
const WORKSPACE_MOVE_TOPIC_ID = 103573; // inline manual 'workspace move (103573)' topic id

const MOVE_WS_PAYLOAD_ATTR_MAP_BY_MODULE = {
	'ticket': {
		'group': 'group_id',
		'agent': 'responder_id'
	},
	'default': {
		'group': 'group_id',
		'agent': 'owner_id'
	}
}

const SAMPLE_DASHBOARD_IMG_PATH = {
	it: '/a/assets/images/module-dashboard/new-sample-dashboard-it.jpg',
	hr: '/a/assets/images/module-dashboard/new-sample-dashboard-hr.jpg',
	finance: '/a/assets/images/module-dashboard/new-sample-dashboard-finance.jpg',
	facilities: '/a/assets/images/module-dashboard/new-sample-dashboard-facilities.jpg',
	legal: '/a/assets/images/module-dashboard/new-sample-dashboard-legal.jpg',
	all_purpose: '/a/assets/images/module-dashboard/new-sample-dashboard-all_purpose.jpg',
	blank_template: '/a/assets/images/module-dashboard/new-sample-dashboard-blank_template.jpg',
};

const WS_ROLES_SCOPE_LEVELS = [
	'account_level_blocked',
	'business_agent_blocked_privileges',
	'business_ws_blocked_privileges',
	'business_agent_it_ws_blocked_privileges',
	'account_level_report_blocked',
	'account_level_elevated',
	'workspace_level_elevated',
	'account_level_report_elevated',
	'workspace_level_report_elevated'
];

const WS_PREVIEW_SUPPORT_ARTICLE_LINK = 'https://support.freshservice.com/en/support/solutions/articles/50000010585-managing-in-setup-workspaces-to-preview-the-experience-before-publishing';

const getTableConfig = (intl) => {
	return [
		{
			"name": "name",
			"valuePath": "name",
			"label": intl.t('fs.common.workspace'),
			"position": 1,
			"hidden": false,
			"isResizable": true,
			"isSortable": false,
			"sortKey": "name",
			"width": 100,
			"minWidth": 100,
			"cellComponent": "admin/module-workspaces/list/table/cell-components/workspace-redirection-cell",
		},
		{
			"name": "description",
			"valuePath": "description",
			"label": intl.t('fs.common.description'),
			"position": 2,
			"hidden": false,
			"isResizable": true,
			"isSortable": false,
			"sortKey": "description",
			"width": 150,
			"minWidth": 100,
			"cellComponent": "ui-components/ember-table-wrapper/common-cell-components/description-cell",
		},
		{
			"name": "workspaceManagers",
			"valuePath": "workspaceManagers",
			"label": intl.t('fs.workspaces.workspace_managers'),
			"position": 3,
			"hidden": false,
			"isResizable": true,
			"isSortable": false,
			"sortKey": "description",
			"width": 100,
			"minWidth": 100,
			"cellComponent": "admin/module-workspaces/list/table/cell-components/workspace-managers-cell",
		},
		{
			"name": "agentIds",
			"valuePath": "agentIds.length",
			"label": intl.t('fs.workspaces.workspace_agents'),
			"position": 4,
			"hidden": false,
			"isResizable": true,
			"isSortable": false,
			"sortKey": "agentIds.length",
			"width": 60,
			"minWidth": 100,
			"cellComponent": "admin/module-workspaces/list/table/cell-components/workspace-agent",
		},
		{
			"name": "state",
			"valuePath": "state",
			"label": intl.t('fs.common.state'),
			"position": 5,
			"hidden": false,
			"isResizable": true,
			"isSortable": false,
			"sortKey": "state",
			"width": 60,
			"minWidth": 100,
			"cellComponent": "admin/module-workspaces/list/table/cell-components/workspace-state-cell",
		}
	];
}

const getWorkspaceMemberConfig = (args) => {
	let {
		workspaceManagers,
		workspaceAgents,
		agentSearchText,
		isSingleWsMode,
		isRestrictedWSForUser,
		intl,
		hasViewAgentPrivilege
	} = args;
	
	return [
		{
			title: intl.t('fs.workspaces.workspace_managers'),
			target: 'manager-list',
			description: intl.t('fs.workspaces.workspace_managers_desc'),
			addMemberText: intl.t('fs.workspaces.add_workspace_manager'),
			members: Object.fromEntries(workspaceManagers),
			emptyStateMessage: intl.t('fs.workspaces.no_managers_added'),
			count: workspaceManagers.length,
			showSection: hasViewAgentPrivilege && !isSingleWsMode && ((agentSearchText.length > 0 && workspaceManagers.length > 0) || agentSearchText.length == 0)
		},
		{
			title: intl.t('fs.workspaces.workspace_agents'),
			target: 'agent-list',
			description: intl.t('fs.workspaces.workspace_agent_desc'),
			addMemberText: intl.t('fs.common.add_agents'),
			members: Object.fromEntries(workspaceAgents),
			emptyStateMessage: intl.t('fs.workspaces.no_agents_added'),
			count: workspaceAgents.length,
			showSection: hasViewAgentPrivilege && !isRestrictedWSForUser && ((agentSearchText.length > 0 && workspaceAgents.length > 0) || agentSearchText.length == 0)
		},
		{
			title: intl.t('fs.workspaces.account_admins'),
			target: 'account-admins',
			description: intl.t('fs.workspaces.account_admins_access_desc'),
			showSection: hasViewAgentPrivilege
		}
	];
};

const getLeftPanelSectionConfig = (args) => {
	let {
		showAccountAdmins,
		isSingleWsMode,
		isRestrictedWSForUser,
		hasViewAgentPrivilege
	} = args;

	return {
		'manager-list': {
			showSection: hasViewAgentPrivilege && !isSingleWsMode
		},
		'agent-list': {
			showSection: !isRestrictedWSForUser
		},
		'account-admins': {
			showSection: showAccountAdmins
		}
	};
};

const getAddMemberModalConfig = (intl) => {
	return {
		'agent-list': {
			title: intl.t('fs.common.add_agents'),
			description: intl.t('fs.workspaces.add_agents_desc'),
			searchPlaceholder: intl.t('fs.workspaces.workspace_admins_placeholder'),
		},
		'manager-list': {
			title: intl.t('fs.workspaces.add_workspace_manager'),
			description: intl.t('fs.workspaces.add_manager_desc'),
			searchPlaceholder: intl.t('fs.workspaces.add_manager_placeholder'),
		}
	}
}

const FILTER_FIELDS_TO_SHOW_WORKSPACE_NAME = ['default_department', 'default_requester', 'default_created_by', 'custom_lookup', 'custom_multi_lookup', 'default_requester_location_id', 'default_requester_department_ids', 'default_requester_requester_group_ids'];

const BELONGS_TO_LOOKUP_DATA_SOURCE_MAP = {
	2: 'requesters',
	3: 'agents',
	5: 'users'
}

export {
	WORKSPACE_ERROR_CODES,
	WORKSPACE_FIELDS,
	WORKSPACE_FORM,
	TOAST_MESSAGES,
	GLOBAL_WORKSPACE_DISPLAY_ID,
	PRIMARY_WORKSPACE_DISPLAY_ID,
	GLOBAL_WORKSPACE_TEMPLATE_TYPE,
	WORKSPACE_STATES,
	API_URLS,
	IMAGE_CROP_OPTIONS,
	WORKSPACE_ICONS,
	IMAGE_FILE_SIZE_MAX_IN_MB,
	REQUEST_INTERVAL_MS,
	WORKSPACE_LOGO_URL,
	ROLE_TYPES,
	TEMPLATE_TYPES,
	LICENCE_TYPES,
	ROLE_SCOPES,
	GROUPS_SCOPE_ID,
	MAX_GROUPS_TO_SHOW,
	MAX_ROLES_TO_SHOW,
	MAX_BULK_AGENTS,
	WORKSPACE_TEMPLATES_LIST,
	GROUP_SCOPES,
	MOVE_WS_PAYLOAD_ATTR_MAP_BY_MODULE,
	WORKSPACE_MOVE_TOPIC_ID,
	SAMPLE_DASHBOARD_IMG_PATH,
	WS_ROLES_SCOPE_LEVELS,
	getTableConfig,
	getWorkspaceMemberConfig,
	getLeftPanelSectionConfig,
	getAddMemberModalConfig,
	WS_PREVIEW_SUPPORT_ARTICLE_LINK,
	WORKSPACE_MANAGER_ROLES,
	GROWTHPLAN,
	FILTER_FIELDS_TO_SHOW_WORKSPACE_NAME,
	BELONGS_TO_LOOKUP_DATA_SOURCE_MAP
}
