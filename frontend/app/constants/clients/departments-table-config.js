import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	PER_PAGE: 30,
	DEFAULT_QUERY_PARAM_VALUES: {
		'order_by': 'name',
		'order_type': 'desc'
	},
	TABLE_COLUMN_WIDTHS: {
		name: 120
	},
  SORTABLE_COLUMNS: [
		'name'
  ],
	CELL_COMPONENTS_MAP: {
    name: 'module-clients/details/link-cell',
  },
  PRESERVE_VALUE_PATH: true
}

const TABLE_HEADERS = [
	{
		id: 'name',
		name: 'name',
		position: 1,
		label: 'fs.clients.column_headers.department_name',
		key: 'name',
		selected: true,
		default: true,
    isSortable: true
	}
];

export { TABLE_CONFIG, TABLE_HEADERS };
