/**
 * Base constant for all table configs.
 * To be extended and used as per requirement in each table implementation
 *
 * Sample usage: `/constants/tickets/table-config.js`
 */
const TABLE_CONFIG = {
	PER_PAGE: 30,

	TOTAL_RECORD_LIMIT: 10000,

	DEFAULT_COLUMN_WIDTH: 150,

	DEFAULT_COLUMN_MIN_WIDTH: 100,

	DEFAULT_CELL_COMPONENT:
		'ui-components/ember-table-wrapper/common-cell-components/default-cell',

	TABLE_COLUMN_WIDTHS: {
		// <col_name>: <col_width_as_number>
	},

	TABLE_COLUMN_MIN_WIDTHS: {
		// <col_name>: <col_min_width_as_number>
	},

	PRESERVE_VALUE_PATH: false,

	SORT_PARAMS: (/*intl*/) => {
		return [
			{
				// { sortKey: <key_to_be_used_in_sort>, label: intl.t(<translation_string_path>) }
			},
		]
	},

	MANDATE_COLUMNS: [
		// <col_name>, ...
	],

	DEFAULT_CHECKBOX_COLUMN: {
		name: 'isSelected',
		valuePath: 'isSelected',
		label: '',
		position: 1,
		canDisable: false,
		hidden: false,
		width: 38,
		isResizable: false,
		isSortable: false,
		cellComponent:
			'ui-components/ember-table-wrapper/common-cell-components/checkbox-cell',
		headerCellClassNames: 'cell_check_box_header',
		cellClassNames: 'cell_check_box_item',
		isFixed: 'left',
	},

	FIXED_COLS_DRAG_HANDLE_COLUMN: {
		name: 'dragHandle',
		valuePath: 'dragHandle',
		label: '',
		canDisable: false,
		hidden: true, // to be set to `false` based on `enableDragDropFreezeColumns` flag in the component
		width: 2,
		isResizable: false,
		isSortable: false,
		cellComponent: 'ui-components/ember-table-wrapper/fixed-column-drag-handle',
		headerCellClassNames: 'drag_handle_header draggable last in-view',
		cellClassNames: 'drag_handle_item draggable last in-view',
		isFixed: 'left'
	},

	SORT_DIRECTIONS: {
		ASCENDING: 'asc',
		DESCENDING: 'desc',
	},

	CELL_COMPONENTS_MAP: {
		// <column_name>: <component_path> ...
	},

	HEADER_CELL_COMPONENTS_MAP: {
		// <table_header_column_name>: <component_path> ...
	},

	ROW_GREY_OUT_CONDITIONS: [
		{
			// attr: <attr_name>, values: [<values_to_find_in_given_attr>]
		},
	],
	ROW_BOLD_CONDITIONS: [{
		// attr: <attr_name>, values: [<values_to_find_in_given_attr>]
	}],

	CAMELIZE_NESTED_VALUE_IN_HEADER_FOR: [
		//list of header's names for which nested value(model declared relationships) needs to be camelized while building header config
	],

	UNESCAPE_HEADER_LABEL: false // To convert html entities to their respective characters in header labels
};

export { TABLE_CONFIG };
