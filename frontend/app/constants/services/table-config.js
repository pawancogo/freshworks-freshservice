import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,

	FIXED_COLS_DRAG_HANDLE_COLUMN: {
		...DEFAULT_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		hidden: false // Setting `false` enables the drag-drop freeze columns interaction
	},
	TABLE_COLUMN_WIDTHS: {
		display_id: 120,
		service_name: 360,
		status: 200,
		type: 100,
		impact: 100,
		managed_by_group: 180,
		managed_by: 160,
		department: 160
	},
	DEFAULT_QUERY_PARAM_VALUES: { 'include': 'type_fields', 'page': 1, per_page: DEFAULT_TABLE_CONFIG.PER_PAGE, 'order_by': 'health', 'order_type': 'asc' },
	MANDATE_COLUMNS: ['display_id', 'service_name', 'status', 'impact'],

	CELL_COMPONENTS_MAP: {
		service_name: 'module-ams/services/list/name-cell',
		status: 'module-ams/services/list/status-cell',
		type: 'module-ams/services/list/type-cell',
		managed_by_group: 'module-ams/services/list/managed-by-group-cell',
		managed_by: 'module-ams/services/list/managed-by-cell',
		workspace_id: 'module-ams/services/list/workspace-cell',
		custom_field: 'module-ams/services/list/custom-field-cell'
	}
};

const TABLE_HEADERS = (intl) => {
	return [
		{ 'id': 'display_id', 'name': 'display_id', 'position': 1, 'nested': null, 'selected': true, 'fixed': true, 'field_type': null, 'date_only': null, 'frozen': false, 'label': 'Service ID', 'include': null, 'isSortable': false, 'default': true, 'key': 'display_id' },
		{ 'id': 'service_name', 'name': 'service_name', 'position': 1, 'nested': null, 'selected': true, 'fixed': true, 'field_type': null, 'date_only': null, 'frozen': false, 'label': intl.t('fs.services.list.name'), 'include': null, 'isSortable': true, 'default': true, 'key': 'name' },
		{ 'id': 'status', 'name': 'status', 'position': 2, 'nested': null, 'selected': true, 'fixed': true, 'field_type': null, 'date_only': null, 'frozen': false, 'label': intl.t('fs.services.list.status'), 'include': null, 'default': true, 'isSortable': true, 'key': 'health' },
		{ 'id': 'type', 'name': 'type', 'position': 3, 'nested': null, 'selected': true, 'fixed': true, 'field_type': null, 'date_only': null, 'frozen': false, 'label': intl.t('fs.services.list.type'), 'include': null, 'default': true, 'isSortable': true, 'key': 'asset_type_id' },
		{ 'id': 'impact', 'name': 'impact', 'position': 4, 'nested': null, 'selected': true, 'fixed': true, 'field_type': null, 'date_only': null, 'frozen': false, 'label': intl.t('fs.services.list.impact'), 'include': null, 'default': true, 'isSortable': true, 'key': 'impact' },
		{ 'id': 'workspace_id', 'name': 'workspace_id', 'position': 5, 'nested': null, 'selected': true, 'fixed': true, 'field_type': null, 'date_only': null, 'frozen': false, 'label': intl.t('fs.common.workspace'), 'include': null, 'default': true, 'isSortable': false, 'key': 'workspace_id' },
		{ 'id': 'managed_by_group', 'name': 'managed_by_group', 'position': 6, 'nested': null, 'selected': true, 'fixed': true, 'field_type': null, 'date_only': null, 'frozen': false, 'label': intl.t('fs.services.list.managed_by_grp'), 'include': null, 'default': true, 'isSortable': true, 'key': 'group_name' },
		{ 'id': 'managed_by', 'name': 'managed_by', 'position': 7, 'nested': null, 'selected': true, 'fixed': true, 'field_type': null, 'date_only': null, 'frozen': false, 'label': intl.t('fs.services.list.managed_by'), 'include': null, 'default': true, 'isSortable': true, 'key': 'agent_name' }
	]
}

const TABLE_HEADER_CUSTOM = { 'id': null, 'name': null, 'position': -1, 'nested': null, 'selected': false, 'fixed': false, 'field_type': 'custom_field', 'date_only': null, 'frozen': false, 'label': '', 'include': null, 'default': true, 'isSortable': false, 'key': null };

export {
	TABLE_CONFIG,
	TABLE_HEADERS,
	TABLE_HEADER_CUSTOM
};
