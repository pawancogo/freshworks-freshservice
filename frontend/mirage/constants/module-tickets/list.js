const defaultTicketFilters = [
	'new_and_my_open', 'unresolved', 'incidents', 'service_requests', 'all_tickets',
	'monitored_by', 'spam', 'deleted', 'requested_by_me', 'ticket_shared_with_me'
];

const hiddenTktFilters = ['open', 'overdue', 'due_today', 'on_hold', 'new'];

const hiddenTktFiltersData = {
	overdue: {
		'id': 'overdue',
		'name': 'Overdue Tickets',
		'default': true,
		'hidden': true,
		'query_hash': [
			{ 'condition': 'due_by', 'operator': 'due_by_op', 'value': ['1'], 'type': 'default' },
			{ 'condition': 'created_at', 'operator': 'is_greater_than', 'value': 'six_months', 'type': 'default' }
		],
		'order_by': 'created_at',
		'order_type': 'desc'
	},
	open: {
		'id': 'open',
		'name': 'Open tickets',
		'default': true,
		'hidden': true,
		'query_hash': [
			{ 'condition': 'status', 'operator': 'is_in', 'value': ['2'], 'type': 'default' },
			{ 'condition': 'created_at', 'operator': 'is_greater_than', 'value': 'six_months', 'type': 'default' }
		],
		'order_by':
			'created_at',
		'order_type': 'desc'
	},
	due_today: {
		'id': 'due_today',
		'name': 'Tickets Due Today',
		'default': true,
		'hidden': true,
		'query_hash': [
			{ 'condition': 'due_by', 'operator': 'due_by_op', 'value': ['2'], 'type': 'default' },
			{ 'condition': 'created_at', 'operator': 'is_greater_than', 'value': 'six_months', 'type': 'default' }
		],
		'order_by': 'created_at',
		'order_type': 'desc'
	},
	on_hold: {
		'id': 'on_hold',
		'name': 'Tickets On Hold',
		'default': true,
		'hidden': true,
		'query_hash': [
			{ 'condition': 'status', 'operator': 'is_in', 'value': [], 'type': 'default' }
		],
		'order_by': 'created_at',
		'order_type': 'desc'
	},
	new: {
		'id': 'new',
		'name': 'New Tickets',
		'default': true,
		'hidden': true,
		'query_hash': [
			{ 'condition': 'status', 'operator': 'is_in', 'value': ['2'], 'type': 'default' },
			{ 'condition': 'responder_id', 'operator': 'is_in', 'value': ['-1'], 'type': 'default' },
			{ 'condition': 'created_at', 'operator': 'is_greater_than', 'value': 'six_months', 'type': 'default' }
		],
		'order_by': 'created_at',
		'order_type': 'desc'
	}
};

export {
	defaultTicketFilters,
	hiddenTktFilters,
	hiddenTktFiltersData
}
