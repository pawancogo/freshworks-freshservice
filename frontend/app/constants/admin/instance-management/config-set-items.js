import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	DEFAULT_CHECKBOX_COLUMN: {
		hidden: true
	},
	CELL_COMPONENTS_MAP: {
		'module': 'admin/instance-management/config-sets/summary/list/module-cell',
		'title': 'admin/instance-management/config-sets/configurations/list/config-name-cell',
		'action': 'admin/instance-management/config-sets/summary/list/action-cell',
		'status': 'admin/instance-management/config-sets/list/status-cell',
		'comments': 'admin/instance-management/config-sets/summary/list/comments-cell'
	}
};

const TABLE_HEADERS = [
	{
		'id': 'module',
		'name': 'module',
		'position': 1,
		'label': 'fs.instance_management.configurations.config_type',
		'selected': true,
		'default': true,
		'key': 'moduleType'
	},
	{
		'id': 'title',
		'name': 'title',
		'position': 2,
		'label': 'fs.instance_management.configurations.config_name',
		'selected': true,
		'default': true,
		'key': 'title'
	},
	{
		'id': 'action',
		'name': 'action',
		'position': 3,
		'label': 'fs.instance_management.configurations.action_on_sync',
		'selected': true,
		'default': true,
		'key': 'actionType'
	},
	{
		'id': 'comments',
		'name': 'comments',
		'position': 4,
		'label': 'fs.instance_management.configurations.comments',
		'selected': true,
		'default': true,
		'key': 'validationMessage'
	}
];

const SYNC_TABLE_HEADERS = [
	{
		'id': 'module',
		'name': 'module',
		'position': 1,
		'label': 'fs.instance_management.configurations.config_type',
		'selected': true,
		'default': true,
		'key': 'moduleType'
	},
	{
		'id': 'title',
		'name': 'title',
		'position': 2,
		'label': 'fs.instance_management.configurations.title_singular',
		'selected': true,
		'default': true,
		'key': 'title'
	},
	{
		'id': 'status',
		'name': 'status',
		'position': 4,
		'label': 'fs.common.status',
		'selected': true,
		'default': true,
		'key': 'status'
	},
	{
		'id': 'comments',
		'name': 'comments',
		'position': 5,
		'label': 'fs.instance_management.configurations.comments',
		'selected': true,
		'default': true,
		'key': 'validationMessage'
	}
];

const MODULE_CONFIG = {
	module: 'config-set-item',
	columnCustomizer: {
		skipHeaders: {}
	},
	perPage: 30,
	maxColSelection: 10
};

export {
	TABLE_CONFIG,
	TABLE_HEADERS,
	SYNC_TABLE_HEADERS,
	MODULE_CONFIG
}