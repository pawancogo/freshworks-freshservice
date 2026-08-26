import { TICKET_STATUS_KEY_BY_VALUE } from 'freshservice/constants/ticket';
import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,

	FIXED_COLS_DRAG_HANDLE_COLUMN: {
		...DEFAULT_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		hidden: false // Setting `false` enables the drag-drop freeze columns interaction
	},

	TABLE_COLUMN_WIDTHS: {
		display_id: 120,
		ticket_subject: 390,
		requester: 200,
		state: 136,
		status: 120,
		skill_name: 200,
		priority: 144,
		assigned_to: 220,
		sla_status: 150,
		source: 120,
		created_at_date: 160,
		custom_multi_select_dropdown: 260,
		custom_multi_lookup: 260 // field_type
	},

	SORT_PARAMS: (intl) => {
		return [
			{ sortKey: 'due_by', label: intl.t('fs.common.due_by_time') },
			{ sortKey: 'created_at', label: intl.t('fs.common.date_created') },
			{ sortKey: 'updated_at', label: intl.t('fs.common.last_modified') },
			{ sortKey: 'priority', label: intl.t('fs.common.priority') },
			{ sortKey: 'status', label: intl.t('fs.common.status') }
		]
	},

	MANDATE_COLUMNS: ['display_id', 'ticket_subject', 'requester'],

	ARCHIVED_VIEW_HIDDEN_COLUMNS: ['state', 'planned_start_date', 'planned_end_date', 'planned_effort', 'created_by'],

	CELL_COMPONENTS_MAP: {
		ticket_subject: 'module-itil-common/ember-table-components/subject-cell',
		requester: 'module-itil-common/ember-table-components/requester-cell',
		created_by: 'module-itil-common/ember-table-components/requester-cell',
		state: 'module-tickets/list/ember-table-components/state-cell',
		sla_status: 'module-tickets/list/ember-table-components/sla-status-cell',
		status: 'ui-components/quick-assign/status-dropdown',
		priority: 'ui-components/quick-assign/priority-dropdown',
		assigned_to: 'ui-components/assign-to',
		created_at_date:
			'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		updated_at_date:
			'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		due_date:
			'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		closed_at_date:
			'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		resolved_date:
		'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		custom_checkbox:
			'ui-components/ember-table-wrapper/common-cell-components/checkbox-value-cell',
		custom_multi_select_dropdown: 'ui-components/ui-pills',
		custom_date:
			'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		custom_multi_lookup: 'ui-components/ui-pills',
		workspace_id: 'module-itil-common/ember-table-components/workspace-cell',
		planned_start_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		planned_end_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		skill_name: 'module-tickets/list/ember-table-components/skill-cell',
		xla_score: 'module-itil-common/ember-table-components/experience-cell',
	},

	HEADER_CELL_COMPONENTS_MAP: {
		skill_name: 'module-tickets/list/ember-table-components/skill-header-cell'
	},

	// Grey out table row for closed/resolved tickets
	ROW_GREY_OUT_CONDITIONS: [
		{
			attr: 'status',
			values: [
				TICKET_STATUS_KEY_BY_VALUE.CLOSED,
				TICKET_STATUS_KEY_BY_VALUE.RESOLVED,
			],
		},
	],

	CAMELIZE_NESTED_VALUE_IN_HEADER_FOR: ['requester_location', 'requester_vip']
};

TABLE_CONFIG['DEFAULT_CHECKBOX_COLUMN']['checkboxHint'] = 'humanDisplayId'; //hint to associate the checkbox to a column in the table(a11y screen reader purposes)

export { TABLE_CONFIG };
