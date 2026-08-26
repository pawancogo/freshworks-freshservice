import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

const MODULE_CONFIG = {
	module: 'asset',
	rootModule: null, // used if MODULE_CONFIG is overridded
	moduleViewModel: 'asset-view-filter',
	defaultView: 'all',
	deletedView: 'deleted',
	queryParams: ['page', 'order_by', 'order_type', 'query_hash'],
	// Will be added for asset controller 
	// viewIndexRoute: EMBER_ROUTES.assets.view.index.name,
	// viewRoute: EMBER_ROUTES.assets.view.show.name,
	viewList: {
		burgerMenuCustomClass: 'module-view-list assets-view-list',
		menuTriggerCustomClass: 'module-view-list-trigger'
	},
	restrictedFilterViews: ['deleted'],
	skippedFieldsForRestrictedViews: [],
	maxColSelection: 10,
	perPage: 30,
	columnCustomizer: {
		skipHeaders: {} 
	},
	API: {
		exportFieldsURL: 'assets/export'
	},
	workspacePrivilege: 'view_ci'
};

const CMDB_SHOW_PAGE_PATH = '/cmdb/items';
const CLOUD_COMPUTE_RESOURCE_URL = `${CMDB_SHOW_PAGE_PATH}?filter_name=cloud_discovery`;

const ASSET_REF_MOD_MAP = {
	110000000000000: 'cloud-asset'
};

const ASSET_FIELD_TYPE = {
	GENERAL: 0,
	ASSIGNMENT: 1,
	TYPE_FIELD: 2
};

const SEARCH_SORTABLE_FIELDS = new Set(
	['name', 'ci_type_name', 'location_name', 'used_by', 'department_name', 'agent_name', 'impact', 'asset_tag', 'group_name']
)

const getLast30Days = (momentService) => {
	const from = momentService.moment().add(-30, 'days');
	const to = momentService.moment();
	return {from, to};
}

// in reverse since we are unshifting non-default views in view-list component
const ASSET_VIEW_CONFIGS = (momentService) => ([
	{
		id: 'deleted',
		name: 'fs.common.module_views.default_views.deleted',
		default: false,
		params: {
			view: 'deleted'
		},
		query_hash: [],
		order_by: 'name',
		order_type: 'desc',
	},
	{
		id: 'last_30_days',
		name: 'fs.common.module_views.default_views.added_last_n_days',
		default: false,
		t: {
			n: 30
		},
		query_hash: [
			{condition: 'workspace_id', operator: 'is', value: GLOBAL_WORKSPACE_DISPLAY_ID, type: 'default'},
			{condition: 'asset_type', operator: 'is', value: '-1', type: 'default'},
			{condition: 'created_at', operator: 'is_greater_than', value: getLast30Days(momentService), type: 'default'}
		],
		order_by: 'created_at',
		order_type: 'desc'
	},
	{
		id: 'all',
		name: 'fs.common.module_views.default_views.all',
		default: false,
		params: {},
		query_hash: [
			{condition: 'workspace_id', operator: 'is', value: GLOBAL_WORKSPACE_DISPLAY_ID, type: 'default'},
			{condition: 'asset_type', operator: 'is', value: '-1', type: 'default'}
		],
		order_by: 'name',
		order_type: 'desc',
	}
]);


const CONFIRMATION_MODAL_CONFIGS = (actionType) => {
	const configObj =  {
		'BULK_DELETE': {
			title: 'fs.common.delete_confirmation',
			submitText: 'fs.common.delete',
			submitButtonClass: 'btn-danger',
			content: 'fs.tcpr_common.details.quick_actions.delete_module'
		},
		'BULK_DELETE_MULTIPLE': {
			title:  'fs.common.delete_confirmation',
			submitText: 'fs.common.delete',
			submitButtonClass: 'btn-danger',
			content: 'fs.bulk_actions.delete_entities'
		},
		'BULK_DELETE_FOREVER': {
			title: 'fs.common.delete_confirmation',
			submitText: 'fs.common.delete',
			submitButtonClass: 'btn-danger',
			content: 'fs.tcpr_common.details.quick_actions.delete_module_forever'
		},
		'BULK_DELETE_FOREVER_MULTIPLE': {
			title: 'fs.common.delete_confirmation',
			submitText: 'fs.common.delete',
			submitButtonClass: 'btn-danger',
			content: 'fs.bulk_actions.delete_entities_forever'
		},
		'BULK_RESTORE': {
			title:  'fs.common.restore_confirmation',
			submitText: 'fs.common.restore',
			submitButtonClass: 'btn-success',
			content: 'fs.bulk_actions.restore_module'
		},
		'BULK_RESTORE_MULTIPLE': {
			title:  'fs.common.restore_confirmation',
			submitText: 'fs.common.restore',
			submitButtonClass: 'btn-success',
			content: 'fs.bulk_actions.restore_entities'
		},
		'EMPTY_TRASH': {
			title:  'fs.common.empty_trash',
			submitText: 'fs.common.yes',
			submitButtonClass: 'btn-danger',
			content: 'fs.bulk_actions.trash_entities'
		}
	};

	return configObj[actionType];
};

const getResponseMessageOnActionType =  (actionType) => {
	const responseMessageObj = {
		EMPTY_TRASH: {
			succMsg: 'fs.bulk_actions.clear_trash_success_msg',
			failMsg: 'fs.bulk_actions.clear_trash_failure_msg'
		},
		BULK_DELETE_FOREVER: {
			succMsg: 'fs.bulk_actions.delete_forever_success_message',
			failMsg: 'fs.bulk_actions.delete_failure_message'
		},
		BULK_RESTORE: {
			succMsg: 'fs.bulk_actions.restore_success_message',
			failMsg: 'fs.bulk_actions.restore_failure_message'
		},
		BULK_DELETE: {
			succMsg: 'fs.bulk_actions.moved_to_trash',
			failMsg: 'fs.bulk_actions.delete_failure_message'
		}
	};
	return responseMessageObj[actionType];
}

const BULK_OPTIONS_API_CONFIG = {
    BULK_DELETE: 'bulk-destroy',
	BULK_RESTORE: 'bulk-restore',
	BULK_DELETE_FOREVER: 'bulk-delete-forever',
	EMPTY_TRASH: 'empty-trash'
};

const getApiConfigOnActionType = (module, actionType) => {
    return `${module}/${BULK_OPTIONS_API_CONFIG[actionType]}`
};

const getModuleLabel = (moduleConfig, count) => {
	return count > 1 ? moduleConfig.moduleLabel : moduleConfig.moduleLabelSingular;
}

const FIELD_LABEL_MAP = {
	name: 'fs.common.display_name',
	asset_tag: 'fs.common.asset_tag',
	asset_type: 'fs.common.asset_type',
	location: 'fs.common.location',
	impact: 'fs.common.impact',
	description: 'fs.common.description',
	end_of_life: 'fs.common.end_of_life',
	workspace_id: 'fs.common.workspace',
	requester: 'fs.common.used_by',
	agent: 'fs.common.managed_by',
	group: 'fs.common.managed_by_group',
	group_name: 'fs.common.managed_by_group'
};

const DEFAULT_QUERY_PARAM_VALUES = {
	page: 1,
	order_by: 'name',
	order_type: 'desc'
};

const QUERY_REQUEST_TYPE = {
	filter: 'filter',
	search: 'search'
};

// For Export in list view
const EXPORT_NAME_ALIAS = {
	location_name: 'location',
	department_name: 'department_id',
	agent_name: 'agent',
	used_by: 'requester',
	group_name: 'group',
	ci_type_name: 'asset_type',
	workspace: 'workspace_id'
};

const EXPORT_EXCLUDED_FIELDS = new Set(
	['created_at', 'updated_at', 'author_type', 'discovery_enabled']
);

const EXPORT_DEFAULT_FIELDS = {
	name: true
};

const EXPORT_TYPE_FORMAT_OPTIONS = [
	{ id: 'current_view', label: 'fs.common.export_fields.current_view' },
	{ id: 'asset_type', label: 'fs.common.asset_type' }
]; 

const ASSET_FORM_TYPES = {
	FILTER: 'filter',
	EXPORT: 'export'
};

export {
	MODULE_CONFIG,
	CMDB_SHOW_PAGE_PATH,
	CLOUD_COMPUTE_RESOURCE_URL,
	ASSET_VIEW_CONFIGS,
	ASSET_REF_MOD_MAP,
	SEARCH_SORTABLE_FIELDS,
	ASSET_FORM_TYPES,
	ASSET_FIELD_TYPE,
	QUERY_REQUEST_TYPE,
	FIELD_LABEL_MAP,
	DEFAULT_QUERY_PARAM_VALUES,
	EXPORT_NAME_ALIAS,
	EXPORT_EXCLUDED_FIELDS,
	EXPORT_DEFAULT_FIELDS,
	EXPORT_TYPE_FORMAT_OPTIONS,
	CONFIRMATION_MODAL_CONFIGS,
	getApiConfigOnActionType,
	getModuleLabel,
	getResponseMessageOnActionType
};