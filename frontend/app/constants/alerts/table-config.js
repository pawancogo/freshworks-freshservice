import { ALERT_RESOLVED } from 'freshservice/constants/ams/common';
import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,

	FIXED_COLS_DRAG_HANDLE_COLUMN: {
		...DEFAULT_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		hidden: false // Setting `false` enables the drag-drop freeze columns interaction
	},

	TABLE_COLUMN_WIDTHS: {
		display_id: 120,
		subject: 390,
		severity: 200,
		state: 120,
		workspace: 120,
		acknowledged_by: 200,
		updated_at: 220,
		created_at: 220,
		incident: 120,
		resource: 200,
		tags: 220,
		integration: 200,
		assets: 220
	},

	PER_PAGE: 30,
	ARCHIVED_ALERTS_PER_PAGE: 20,

	HEADERS_INCLUDE: [],

	MANDATE_COLUMNS: ['display_id', 'id', 'subject'],

	CELL_COMPONENTS_MAP: {
		subject: 'module-ams/list/table-components/subject-cell',
		severity: 'module-ams/list/table-components/severity-cell',
		state: 'module-ams/list/table-components/state-cell',
		workspace: 'module-itil-common/ember-table-components/workspace-cell',
		acknowledged_by: 'module-ams/list/table-components/acknowledged-by-cell',
		updated_at: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		created_at: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		occurrence_time: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		incident: 'module-ams/list/table-components/incident-cell',
		tags: 'module-ams/list/table-components/tag-cell',
		integration: 'module-ams/list/table-components/integration-cell',
		assets: 'module-ams/list/table-components/asset-cell',
		custom_date_time: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		custom_url: 'ui-components/ember-table-wrapper/common-cell-components/link-cell',
	},

	SORTABLE_COLUMNS: [
		'display_id',
		'severity',
		'state',
		'workspace_id',
		'occurrence_time',
		'updated_at',
	],

	// Grey out table row for resolved alerts
	ROW_GREY_OUT_CONDITIONS: [
		{
			attr: 'state',
			values: [ALERT_RESOLVED],
		},
	]

};

export { TABLE_CONFIG };
