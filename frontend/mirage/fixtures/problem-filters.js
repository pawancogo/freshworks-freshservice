export default [
	{
		id: 'my_open',
		name: 'New & My Open problems',
		default: true,
		query_hash: [
			{
				condition: "status",
				operator: "is_in",
				value: [
					1
				],
				type: "default"
			},
			{
				condition: "agent_id",
				operator: "is_in",
				value: [
					"-1",
					"0"
				],
				type: "default"
			},
			{
				condition: "created_at",
				operator: "is_greater_than",
				value: "six_months",
				type: "default"
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
	},
	{
		id: 'unassigned',
		name: 'Unassigned problems',
		default: true,
		query_hash: [
			{
				condition: "agent_id",
				operator: "is_in",
				value: [
					"-1"
				],
				type: "default"
			},
			{
				condition: "created_at",
				operator: "is_greater_than",
				value: "six_months",
				type: "default"
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
	},
	{
		id: 'change_requested',
		name: 'Change Requested problems',
		default: true,
		query_hash: [
			{
				condition: "status",
				operator: "is_in",
				value: [
					2
				],
				type: "default"
			},
			{
				condition: "created_at",
				operator: "is_greater_than",
				value: "six_months",
				type: "default"
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
	},
	{
		id: 'closed',
		name: 'Closed problems',
		default: true,
		query_hash: [
			{
				condition: "status",
				operator: "is_in",
				value: [
					3
				],
				type: "default"
			},
			{
				condition: "created_at",
				operator: "is_greater_than",
				value: "six_months",
				type: "default"
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
	},
	{
		id: 'monitored_by',
		name: "Problems I'm Watching",
		default: true,
		query_hash: [
			{
				condition: 'watcher_ids',
				operator: 'is_in',
				value: ['0'],
				type: 'default',
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default',
			},
		],
		order_by: 'created_at',
		order_type: 'desc',
	},
	{
		id: 'deleted',
		name: 'Trash',
		default: true,
	},
	{
		id: 'known_error',
		name: 'All Known Errors',
		default: true,
		query_hash: [
			{
				condition: "known_error",
				operator: "is_in",
				value: [
					1
				],
				type: "default"
			},
			{
				condition: "created_at",
				operator: "is_greater_than",
				value: "six_months",
				type: "default"
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
	},
	{
		id: 'all',
		name: 'All problems',
		default: true,
		query_hash: [
			{
				condition: "created_at",
				operator: "is_greater_than",
				value: "six_months",
				type: "default"
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
	},
	{
		id: 34,
		created_at: '2021-03-07T18:00:28+05:30',
		updated_at: '2021-03-07T18:00:28+05:30',
		name: 'My Problems',
		default: false,
		visibility: 1,
		user_id: 1,
		group_id: null,
		query_hash: [
			{
				condition: "agent_id",
				operator: "is_in",
				value: [
					"0"
				],
				type: "default"
			},
			{
				condition: "created_at",
				operator: "is_greater_than",
				value: "six_months",
				type: "default"
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
	},
	{
		id: 35,
		name: 'My Closed Problems',
		created_at: '2021-03-07T18:00:28+05:30',
		updated_at: '2021-03-07T18:00:28+05:30',
		default: false,
		visibility: 1,
		user_id: 1,
		group_id: null,
		query_hash: [
			{
				condition: "status",
				operator: "is_in",
				value: [
					"3"
				],
				type: "default"
			},
			{
				condition: "agent_id",
				operator: "is_in",
				value: [
					"0"
				],
				type: "default"
			},
			{
				condition: "created_at",
				operator: "is_greater_than",
				value: "six_months",
				type: "default"
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
	},
];
