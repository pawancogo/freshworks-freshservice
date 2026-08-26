import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	PER_PAGE: 30,
	TABLE_COLUMN_WIDTHS: {
		name: 100,
		email: 200,
		phone: 100,
		location_name: 100,
		activation_status: 100
	},
	SORTABLE_COLUMNS: ['name', 'email', 'phone', 'location_name', 'activation_status'],
	CELL_COMPONENTS_MAP: {
		name: 'module-clients/details/link-cell',
		activation_status: 'module-clients/details/email-activation',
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
		label: 'fs.clients.column_headers.contact_name',
		key: 'name',
		selected: true,
		default: true,
		isSortable: true
	},
	{
		id: 'email',
		name: 'email',
		position: 2,
		label: 'fs.common.user_fields.email',
		key: 'primaryEmail',
		selected: true,
		default: true,
		isSortable: true
	},
	{
		id: 'phone',
		name: 'phone',
		position: 3,
		label: 'fs.clients.details.cards.fields.phone_number',
		key: 'workPhoneNumber',
		selected: true,
		default: true,
		isSortable: true
	},
	{
		id: 'location_name',
		name: 'location_name',
		position: 4,
		label: 'fs.modules.Location',
		key: 'locationName',
		selected: true,
		default: true,
		isSortable: true
	},
	{
		id: 'activation_status',
		name: 'activation_status',
		position: 5,
		label: '',
		key: 'hasLoggedIn',
		selected: true,
		default: true,
		isSortable: false
	}
];

const SORT_KEY_MAP = {
	name: 'name',
	primaryEmail: 'email',
	workPhoneNumber: 'phone',
	locationName: 'location_name',
	hasLoggedIn: 'email_activation'
};

const FILTER_STATE = {
	ALL: 'all',
	VERIFIED: 'verified',
	UNVERIFIED: 'unverified',
	VIP_USER: 'vip_user',
	DELETED: 'deleted',
	BLOCKED: 'blocked'
};

const CONTACT_FILTERS = {
	[FILTER_STATE.ALL]: { id: 'all', label: 'fs.clients.contact.all_contacts' },
	[FILTER_STATE.VIP_USER]: { id: 'vip_user', label: 'fs.common.vip' },
	[FILTER_STATE.VERIFIED]: { id: 'verified', label: 'fs.common.verified' },
	[FILTER_STATE.UNVERIFIED]: { id: 'unverified', label: 'fs.clients.contact.unverified' },
	[FILTER_STATE.DELETED]: { id: 'deleted', label: 'fs.common.deactivated' },
	[FILTER_STATE.BLOCKED]: { id: 'blocked', label: 'fs.clients.contact.blocked' }
}

const CONTACT_UPDATE_REASON = {
	FILTER: 'filter',
	PAGINATION: 'pagination',
	SEARCH: 'search',
	INIT: 'init',
	SORT: 'sort'
}

export { TABLE_CONFIG, TABLE_HEADERS, SORT_KEY_MAP, CONTACT_FILTERS, FILTER_STATE, CONTACT_UPDATE_REASON };
