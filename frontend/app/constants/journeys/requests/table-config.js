import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';
import { STATUS_NOT_SHOWN_IN_LIST } from 'freshservice/constants/module-journeys';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,

	FIXED_COLS_DRAG_HANDLE_COLUMN: {
		...DEFAULT_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		hidden: false // Setting `false` enables the drag-drop freeze columns interaction
	},

	TABLE_COLUMN_WIDTHS: {
		title: 400,
		type: 200,
		owner: 250,
		requester: 200,
		requested_for: 200,
		start_date: 200,
		end_date: 200,
		status: 200
	},

	PER_PAGE: 30,

	CELL_COMPONENTS_MAP: {
		title: 'module-itil-common/ember-table-components/subject-cell-without-popover',
		owner: 'ui-components/assign-to',
		requester: 'module-itil-common/ember-table-components/requester-cell',
		status: 'ui-components/ember-table-wrapper/common-cell-components/status-badge-cell',
		requested_for: 'module-itil-common/ember-table-components/requester-cell',
		start_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
		end_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell'
	},

	ROW_GREY_OUT_CONDITIONS: [
		{
			attr: 'status',
			values: STATUS_NOT_SHOWN_IN_LIST,
		},
	]

};

export { TABLE_CONFIG };
