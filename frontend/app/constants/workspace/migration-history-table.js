import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	TABLE_COLUMN_WIDTHS: {
		type: 100,
		target: 100,
		created_by: 100,
		created: 100,
		formatted_moved_count: 100,
		filters_used: 100,
		migration_status_meta: 140,
		url: 140
	},

	CELL_COMPONENTS_MAP: {
		created_by: 'ui-components/ember-table-wrapper/common-cell-components/default-cell',
		created: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		filters_used: 'ui-components/ember-table-wrapper/common-cell-components/list-cell',
		migration_status_meta: 'ui-components/ember-table-wrapper/common-cell-components/status-badge-cell',
		url: 'ui-components/ember-table-wrapper/common-cell-components/download-btn-cell',
	},
	DEFAULT_CHECKBOX_COLUMN: {
		...DEFAULT_TABLE_CONFIG.DEFAULT_CHECKBOX_COLUMN,
		hidden: true
	}
}

export { TABLE_CONFIG };
