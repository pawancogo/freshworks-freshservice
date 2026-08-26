import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	DEFAULT_CHECKBOX_COLUMN: {
		hidden: true
	},
	CELL_COMPONENTS_MAP: {
		'name': 'admin/instance-management/sync-history/list/name-cell',
		'status': 'admin/instance-management/config-sets/list/status-cell',
		'updated_at': 'admin/instance-management/config-sets/configurations/list/updated-at-cell'
	},
	DEFAULT_QUERY_PARAM_VALUES: {
		'order_by': 'updated_at',
		'order_type': 'desc'
	},
	SORT_PARAMS: (intl) => {
		return [
			{ sortKey: 'name', label: intl.t('fs.instance_management.config_set.name') },
			{ sortKey: 'source_instance_name', label: intl.t('fs.instance_management.config_set.table.source') },
			{ sortKey: 'status', label: intl.t('fs.instance_management.config_set.table.status') },
			{ sortKey: 'updated_at', label: intl.t('fs.instance_management.sync_history.table.synced_on') },
			{ sortKey: 'updated_by', label: intl.t('fs.instance_management.sync_history.table.synced_by') }
		]
	}
};

const TABLE_HEADERS = [
	{
		'id': 'name',
		'name': 'name',
		'position': 1,
		'label': 'fs.instance_management.config_set.name',
		'selected': true,
		'default': true,
		'key': 'name'
	},
	{
		'id': 'source_instance_name',
		'name': 'source_instance_name',
		'position': 2,
		'label': 'fs.instance_management.config_set.table.source',
		'selected': true,
		'default': true,
		'key': 'sourceInstanceName'
	},
	{
		'id': 'status',
		'name': 'status',
		'position': 3,
		'label': 'fs.instance_management.config_set.table.status',
		'selected': true,
		'default': true,
		'key': 'status'
	},
	{
		'id': 'updated_at',
		'name': 'updated_at',
		'position': 4,
		'label': 'fs.instance_management.sync_history.table.synced_on',
		'selected': true,
		'default': true,
		'key': 'updatedAt'
	},
	{
		'id': 'updated_by',
		'name': 'updated_by',
		'position': 5,
		'label': 'fs.instance_management.sync_history.table.synced_by',
		'selected': true,
		'default': true,
		'key': 'syncedBy.name'
	}
];

const MODULE_CONFIG = {
	module: 'sync-history',
	columnCustomizer: {
		skipHeaders: {}
	},
	perPage: 30,
	maxColSelection: 10
};

export {
	TABLE_CONFIG,
	TABLE_HEADERS,
	MODULE_CONFIG
}