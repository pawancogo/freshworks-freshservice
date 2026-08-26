import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	CELL_COMPONENTS_MAP: {
		'title': 'admin/instance-management/config-sets/configurations/list/config-name-cell',
		'updated_at': 'admin/instance-management/config-sets/configurations/list/updated-at-cell'
	},
	DEFAULT_QUERY_PARAM_VALUES: {
		'order_by': 'updated_at',
		'order_type': 'desc'
	},
	SORT_PARAMS: (intl) => {
		return [
			{ sortKey: 'title', label: intl.t('fs.instance_management.configurations.config_name') },
			{ sortKey: 'updated_by', label: intl.t('fs.common.last_updated_by') },
			{ sortKey: 'updated_at', label: intl.t('fs.common.last_updated_at') }
		]
	},
};

const TABLE_HEADERS = [
	{
		'id': 'title',
		'name': 'title',
		'position': 1,
		'label': 'fs.instance_management.configurations.config_name',
		'selected': true,
		'default': true,
		'key': 'title'
	},
	{
		'id': 'updated_at',
		'name': 'updated_at',
		'position': 2,
		'label': 'fs.common.last_updated_at',
		'selected': true,
		'default': true,
		'key': 'updatedAt'
	},
	{
		'id': 'updated_by',
		'name': 'updated_by',
		'position': 3,
		'label': 'fs.common.last_updated_by',
		'selected': true,
		'default': true,
		'key': 'updatedBy.name'
	}
];

const MODULE_CONFIG = {
	module: 'instance-configuration',
	columnCustomizer: {
		skipHeaders: {}
	},
	perPage: 30,
	maxColSelection: 10
};

const MODULE_WISE_CONFIG_SELECTION_LIMIT = {
	'JourneyConfiguration': 5
};

export {
	TABLE_CONFIG,
	TABLE_HEADERS,
	MODULE_CONFIG,
	MODULE_WISE_CONFIG_SELECTION_LIMIT
}