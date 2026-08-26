import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	DEFAULT_CHECKBOX_COLUMN: {
		hidden: true
	},
	TABLE_COLUMN_WIDTHS: {
		'action': 80
	},
	CELL_COMPONENTS_MAP: {
		'name': 'admin/instance-management/config-sets/list/name-cell',
		'target_account_id': 'admin/instance-management/config-sets/list/target-cell',
		'status': 'admin/instance-management/config-sets/list/status-cell',
		'created_at': 'admin/instance-management/config-sets/list/created-cell',
		'action': 'admin/instance-management/config-sets/list/action-cell'
	},
	DEFAULT_QUERY_PARAM_VALUES: {
		'order_by': 'created_at',
		'order_type': 'desc'
	},

	SORT_PARAMS: (intl, isMigratePage) => {
		return [
			{ sortKey: 'name', label: intl.t('fs.instance_management.config_set.name') },
			{ sortKey: 'target_account_id', label: intl.t('fs.instance_management.config_set.table.target') },
			{ sortKey: 'status', label: intl.t(`fs.instance_management.config_set.table.${isMigratePage ? 'clone_status' : 'status'}`) },
			{ sortKey: 'created_at', label: intl.t('fs.common.created') }
		]
	}

};

const TABLE_HEADERS = (isMigratePage) => {
	return [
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
			'id': 'target_account_id',
			'name': 'target_account_id',
			'position': 2,
			'label': 'fs.instance_management.config_set.table.target',
			'selected': true,
			'default': true,
			'key': 'targetAccount.name'
		},
		{
			'id': 'status',
			'name': 'status',
			'position': 3,
			'label': `fs.instance_management.config_set.table.${isMigratePage ? 'clone_status' : 'status'}`,
			'selected': true,
			'default': true,
			'key': 'status'
		},
		{
			'id': 'created_at',
			'name': 'created_at',
			'position': 4,
			'label': 'fs.common.created',
			'selected': true,
			'default': true,
			'key': 'createdAt'
		},
		{
			'id': 'updated_by',
			'name': 'updated_by',
			'position': 5,
			'label': 'fs.common.updated_by',
			'selected': true,
			'default': true,
			'key': 'updatedBy.name'
		},
		{
			'id': 'action',
			'name': 'action',
			'position': 6,
			'label': 'fs.common.action',
			'selected': true,
			'default': true,
			'key': 'status'
		}
	];
}

const MODULE_CONFIG = {
	module: 'config-set',
	columnCustomizer: {
		skipHeaders: {}
	},
	perPage: 30,
	maxColSelection: 10
};

const STATUS_CLASS = (status) => {
	switch (status) {
		case 'completed':
		case 'addition':
			return 'success'

		case 'updation':
		case 'partially_failed':
		case 'partially_completed':
		case 'in_progress':
		case 'import_initiated':
			return 'warning'

		case 'deletion':
		case 'permission_failed':
		case 'system_failed':
		case 'validation_failed':
		case 'failed':
			return 'error'

		case 'evaluating':
		case 'not_initiated':
		case 'not_processed':
			return 'white'

		default:
			return 'info'
	}
}

export {
	TABLE_CONFIG,
	TABLE_HEADERS,
	MODULE_CONFIG,
	STATUS_CLASS
}