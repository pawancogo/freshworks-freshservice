export default [
    {
        id: 'my_open',
        name: 'New & My Open Changes',
        default: true,
        query_hash: [
			{
				condition: 'status',
				operator: 'is_in',
				value: [
					1
				],
				type: 'default'
			},
			{
				condition: 'agent_id',
				operator: 'is_in',
				value: [
					'-1',
					'0'
				],
				type: 'default'
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default'
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
    },
    {
        id: 'unassigned',
        name: 'Unassigned Changes',
        default: true,
        query_hash: [
			{
				condition: 'agent_id',
				operator: 'is_in',
				value: [
					'-1'
				],
				type: 'default'
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default'
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
    },
    {
        id: 'closed',
        name: 'Closed Changes',
        default: true,
        query_hash: [
			{
				condition: 'status',
				operator: 'is_in',
				value: [
					6
				],
				type: 'default'
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default'
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
    },
    {
        id: 'release_requested',
        name: 'Changes Awaiting Release',
        default: true,
        query_hash: [
			{
				condition: 'status',
				operator: 'is_in',
				value: [
					2
				],
				type: 'default'
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default'
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
    },
	{
		id: 'monitored_by',
		name: 'Changes I\'m Watching',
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
        default: true
    },
    {
        id: 'all',
        name: 'All Changes',
        default: true,
        query_hash: [
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default'
			}
		],
    },
    {
        id: 34,
        created_at: '2021-03-07T18:00:28+05:30',
		updated_at: '2021-03-07T18:00:28+05:30',
        name: 'My Changes',
        default: false,
        visibility: 1,
		user_id: 1,
		group_id: null,
		query_hash: [
			{
				condition: 'agent_id',
				operator: 'is_in',
				value: [
					'0'
				],
				type: 'default'
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default'
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
    },
    {
        id: 35,
        name: 'My Closed Changes',
        default: false,
        visibility: 1,
		user_id: 1,
		group_id: null,
		query_hash: [
			{
				condition: 'status',
				operator: 'is_in',
				value: [
					'6'
				],
				type: 'default'
			},
			{
				condition: 'agent_id',
				operator: 'is_in',
				value: [
					'0'
				],
				type: 'default'
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default'
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
    },
    {
        id: 36,
        name: 'My Approved Changes',
        'user_id': 10,
        default: false,
        query_hash: []
    },
    {
        id: 37,
        name: 'My Unapproved Changes',
        'user_id': 10,
        default: false,
        query_hash: []
    },
		{
			id: 39,
			name: 'Change with maintenance window',
			default: false,
			visibility: 1,
			user_id: 1,
			group_id: null,
			query_hash: [
				{
					condition: 'change_window_id',
					operator: 'is_in',
					"value":[1],
					type: 'default'
				}
			]
		},
		{
			id: 40,
			name: 'Error change filter',
			default: false,
			visibility: 1,
			user_id: 1,
			group_id: null,
			query_hash: [],
			order_by: 'unapplicable_field'
		}
];
