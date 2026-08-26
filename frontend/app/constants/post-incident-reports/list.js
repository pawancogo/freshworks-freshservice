import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const MI_PREFIX_ID = '#MI-';

const MODULE_CONFIG = {
	module: 'post-incident-report',
	moduleCapitalized: 'Post-incident-report',
	modulePlural: 'post-incident-reports',
	modulePluralCapitalized: 'Post-incident-reports',
	queryParams: ['page', 'order_by', 'order_type', 'per_page', 'query_hash'],
	indexRoute: 'post-incident-reports.index',
	columnCustomizer: {
		// skipHeaders removes the headers from being shown in UI, the removed headers will be mapped
		// to the sorted position of the value assigned to the key
		// ex => position of display_id will be same as title when saving the columns
		skipHeaders: { display_id: 'title' }
	},
	tableHeadersPreferenceSaveURL: 'post-incident-reports/headers',
	tableViewPreferenceURL: 'post-incident-reports/set-view-preference',
	workspaceNotApplicable: false,
	postIncidentReportsCacheKey: "postIncidentReportsParams", // We are storing all post incident reports related localstorage data under this key
};

const DEFAULT_QUERY_HASH = [
	{
		condition: 'workspace_id',
		operator: 'is',
		value: '1',
		type: 'default',
	},
	{
		condition: 'created_at',
		operator: 'is_greater_than',
		value: 'six_months',
		type: 'default',
	},
];

const PIR_VIEW_ID = '1';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,

	FIXED_COLS_DRAG_HANDLE_COLUMN: {
		...DEFAULT_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		hidden: false, // Setting `false` enables the drag-drop freeze columns interaction
	},

	PER_PAGE: 30,
	DEFAULT_QUERY_PARAM_VALUES: {
		page: 1,
		per_page: DEFAULT_TABLE_CONFIG.PER_PAGE,
		order_by: 'created_at',
		order_type: 'desc',
		query_hash: null
	},

	MANDATE_COLUMNS: ['display_id', 'id', 'subject'],

	TABLE_COLUMN_WIDTHS: {
		ticket_id: 120,
		subject: 390,
		state: 120,
		approval_status: 150,
		updated_by: 200,
		impacted_services: 220,
		created_at: 220,
		workspace_id: 120
	},

	CELL_COMPONENTS_MAP: {
		ticket_id: 'module-pir/list/table-components/major-incident-cell',
		subject: 'module-pir/list/table-components/title-cell',
		state: 'module-pir/list/table-components/state-cell',
		approval_status: 'module-pir/list/table-components/approval-status-cell',
		updated_by: 'module-pir/list/table-components/updated-by-cell',
		impacted_services: 'module-pir/list/table-components/impacted-services-cell',
		created_at: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		workspace_id: 'ui-components/ember-table-wrapper/common-cell-components/workspace-cell',
	},

	SORTABLE_COLUMNS: (intl) => {
		return [
			{ sortKey: 'created_at', label: intl.t('fs.common.date_created') },
			{ sortKey: 'state', label: intl.t('fs.common.status') }
		]
	},
};

const NON_PIR_SEARCH_QUERY = '"post_incident_report_display_id:null and ticket_type_id:8 and status:4,5"';

const NON_PIR_QUERY_HASH = [
	{
		condition: 'post_incident_report',
		operator: 'is_not_provided',
		value: 'is_not_provided',
		type: 'default'
	},
	{
		condition: 'ticket_type',
		operator: 'is_in',
		value: ['Major Incident'],
		type: 'default'
	},
	{
		condition: 'status',
		operator: 'is_in',
		value: ['5', '4'],
		type: 'default'
	}
]

export { TABLE_CONFIG, MODULE_CONFIG, MI_PREFIX_ID, NON_PIR_QUERY_HASH, NON_PIR_SEARCH_QUERY, DEFAULT_QUERY_HASH, PIR_VIEW_ID };
