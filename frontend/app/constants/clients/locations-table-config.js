import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	PER_PAGE: 30,
	TABLE_COLUMN_WIDTHS: {
		name: 180,
		contact: 100,
		phone: 100,
		country: 100,
		postal_code: 100
	},
	SORTABLE_COLUMNS: ['name', 'contact', 'phone', 'country', 'postal_code'],
	CELL_COMPONENTS_MAP: {
		name: 'module-clients/details/link-cell',
		more_options: 'module-clients/details/more-options'
	},
	DEFAULT_QUERY_PARAM_VALUES: {
		order_by: 'name',
		order_type: 'desc'
	},
	PRESERVE_VALUE_PATH: true
};

const TABLE_HEADERS = [
	{
		id: 'name',
		name: 'name',
		position: 1,
		label: 'fs.clients.column_headers.location_name',
		key: 'name',
		selected: true,
		default: true,
		isSortable: true
	},
	{
		id: 'contact',
		name: 'contact',
		position: 2,
		label: 'fs.clients.column_headers.contact_name',
		key: 'contactName',
		selected: true,
		default: true,
		isSortable: true
	},
	{
		id: 'phone',
		name: 'phone',
		position: 3,
		label: 'fs.clients.column_headers.contact_number',
		key: 'phone',
		selected: true,
		default: true,
		isSortable: true
	},
	{
		id: 'country',
		name: 'country',
		position: 4,
		label: 'fs.clients.column_headers.country',
		key: 'country',
		selected: true,
		default: true,
		isSortable: true
	},
	{
		id: 'postal_code',
		name: 'postal_code',
		position: 5,
		label: 'fs.clients.column_headers.postal_code',
		key: 'zipcode',
		selected: true,
		default: true,
		isSortable: true
	},
	{
		id: 'more_options',
		name: 'more_options',
		position: 5,
		label: '',
		key: '',
		selected: true,
		default: true,
		isSortable: false
	},
];

export { TABLE_CONFIG, TABLE_HEADERS };
