import { CHANGE_STATUS_KEY_BY_VALUE } from 'freshservice/constants/change';
import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,

	FIXED_COLS_DRAG_HANDLE_COLUMN: {
		...DEFAULT_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		hidden: false // Setting `false` enables the drag-drop freeze columns interaction
	},

	TABLE_COLUMN_WIDTHS: {
		display_id: 120,
		ticket_subject: 390,      // Name form BE is 'ticket_subject' for now for all PCR
		requester: 200,
		status: 120,
		priority: 144,
		assigned_to: 220,
		created_at_date: 160,
		custom_multi_select_dropdown: 260,
		custom_multi_lookup: 260 // field_type
	},

	SORT_PARAMS: (intl) => {
		return [
			{ sortKey: 'created_at', label: intl.t('fs.common.date_created') },
			{ sortKey: 'updated_at', label: intl.t('fs.common.last_modified') },
			{ sortKey: 'priority', label: intl.t('fs.common.priority') },
			{ sortKey: 'status', label: intl.t('fs.common.status') },
		]
	},

	PER_PAGE: 30,

	HEADERS_INCLUDE: ['change_status', 'agent'],

	// (Legacy change table can have 'Subject' alone has a single column)
	MANDATE_COLUMNS: ['display_id', 'ticket_subject'],   // Name form BE is 'ticket_subject' for now for all PCR

	CELL_COMPONENTS_MAP: {
		ticket_subject: 'module-itil-common/ember-table-components/subject-cell', // Name form BE is 'ticket_subject' for now for all PCR
		requester: 'module-itil-common/ember-table-components/requester-cell',
		status: 'ui-components/quick-assign/status-dropdown',
		priority: 'ui-components/quick-assign/priority-dropdown',
		assigned_to: 'ui-components/assign-to',
		created_at_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		updated_at_date:'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		due_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		closed_at_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		custom_checkbox: 'ui-components/ember-table-wrapper/common-cell-components/checkbox-value-cell',
		custom_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		custom_multi_select_dropdown: 'ui-components/ui-pills',
		custom_multi_lookup: 'ui-components/ui-pills',
		workspace: 'module-itil-common/ember-table-components/workspace-cell',
		planned_start_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		planned_end_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell'
	},

	// Grey out table row for closed change
	ROW_GREY_OUT_CONDITIONS: [
		{
			attr: 'status',
			values: [ CHANGE_STATUS_KEY_BY_VALUE.CLOSED ],
		},
	],

	CAMELIZE_NESTED_VALUE_IN_HEADER_FOR: ['requester_location', 'requester_vip']

};

export { TABLE_CONFIG };