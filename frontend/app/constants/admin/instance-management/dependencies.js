import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	DEFAULT_CHECKBOX_COLUMN: {
		hidden: true
	},
	CELL_COMPONENTS_MAP: {
		'module': 'admin/instance-management/config-sets/summary/list/module-cell',
		'title': 'admin/instance-management/config-sets/configurations/list/config-name-cell',
		'required_by': 'admin/instance-management/config-sets/dependencies/list/required-by-cell'
	},
	DEFAULT_QUERY_PARAM_VALUES: {
		'order_by': 'module_type',
		'order_type': 'desc'
	},
	SORT_PARAMS: (intl) => {
		return [
			{ sortKey: 'module_type', label: intl.t('fs.instance_management.configurations.config_type') },
			{ sortKey: 'title', label: intl.t('fs.instance_management.configurations.config_name') }
		]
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
		'key': 'module_type'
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
		'id': 'required_by',
		'name': 'required_by',
		'position': 3,
		'label': 'fs.instance_management.dependencies.required_by',
		'selected': true,
		'default': true,
		'key': 'id'
	}
];

const MODULE_CONFIG = {
	module: 'config-dependency',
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