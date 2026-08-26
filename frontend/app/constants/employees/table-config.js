import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,

	FIXED_COLS_DRAG_HANDLE_COLUMN: {
		...DEFAULT_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		hidden: false // Setting `false` enables the drag-drop freeze columns interaction
	},

	TABLE_COLUMN_WIDTHS: {
		subject: 300,
		initiator: 200,
		created_at: 160,
		status: 300,
		child_ticket_progress: 280,
		date_of_joining: 160
	},

	TABLE_COLUMN_MIN_WIDTHS: {
		status: 240,
		child_ticket_progress: 280,
	},

	SORT_PARAMS: (intl) => [
		{ sortKey: 'initiator', label: intl.t('fs.employee_journeys.initiator') },
		{ sortKey: 'created_at', label: intl.t('fs.common.date_created') },
		{ sortKey: 'status', label: intl.t('fs.common.status') },
	],

	PER_PAGE: 30,

	CELL_COMPONENTS_MAP: {
		subject: 'module-itil-common/ember-table-components/subject-cell-without-popover',
		initiator: 'module-itil-common/ember-table-components/requester-cell',
		created_at: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		status: 'ui-components/ember-table-wrapper/common-cell-components/state-cell-with-popover',
		child_ticket_progress: 'ui-components/ember-table-wrapper/common-cell-components/child-tickets-progress-cell'
	},

	ROW_GREY_OUT_CONDITIONS: [] // Need to define [] as in default conf it is defined as [{}]

};

export { TABLE_CONFIG };
