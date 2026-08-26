export default [
	{
		id: 2,
		created_at: '2021-03-07T18:00:28+05:30',
		updated_at: '2021-03-07T18:00:28+05:30',
		name: 'Copy of New and My Open Tickets',
		default: false,
		visibility: 3,
		user_id: 1,
		group_id: null,
		query_hash: [
			{
				condition: 'status',
				operator: 'is_in',
				value: [2],
			},
			{
				condition: 'responder_id',
				operator: 'is_in',
				value: ['-1', '0'],
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
			},
		],
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
		meta: {
			requester_id: [
				{
					id: 2,
					name: 'Andrea',
				},
			],
		},
	},
	{
		id: 3,
		name: 'New & My Open Tickets - Due tomorrow',
		created_at: '2023-01-30T12:21:55+05:30',
		updated_at: '2023-01-30T12:21:55+05:30',
		default: false,
		visibility: 3,
		user_id: 1,
		group_id: null,
		query_hash: [
			{
				condition: 'status',
				operator: 'is_in',
				value: ['2'],
				type: 'default',
			},
			{
				condition: 'responder_id',
				operator: 'is_in',
				value: ['-1', '0'],
				type: 'default',
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default',
			},
			{
				condition: 'due_by',
				operator: 'due_by_op',
				value: ['3'],
				type: 'default',
			},
		],
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
	},
	{
		id: 4,
		name: 'New & My Open Tickets - Due today',
		created_at: '2023-01-30T16:01:06+05:30',
		updated_at: '2023-01-30T16:01:06+05:30',
		default: false,
		visibility: 3,
		user_id: 1,
		group_id: null,
		query_hash: [
			{ condition: 'status', operator: 'is_in', value: ['2'], type: 'default' },
			{
				condition: 'responder_id',
				operator: 'is_in',
				value: ['-1', '0'],
				type: 'default',
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default',
			},
			{
				condition: 'due_by',
				operator: 'due_by_op',
				value: ['2'],
				type: 'default',
			},
		],
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
	},
	{
		id: 5,
		name: 'New & My Open Tickets - Due in next 8 hrs',
		created_at: '2023-01-30T16:10:50+05:30',
		updated_at: '2023-01-30T16:10:50+05:30',
		default: false,
		visibility: 3,
		user_id: 1000814658,
		group_id: null,
		query_hash: [
			{ condition: 'status', operator: 'is_in', value: ['2'], type: 'default' },
			{
				condition: 'responder_id',
				operator: 'is_in',
				value: ['-1', '0'],
				type: 'default',
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default',
			},
			{
				condition: 'due_by',
				operator: 'due_by_op',
				value: ['4'],
				type: 'default',
			},
		],
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
	},
	{
		id: 6,
		name: 'New & My Open Tickets - Overdue',
		created_at: '2023-01-30T16:22:44+05:30',
		updated_at: '2023-01-30T16:22:44+05:30',
		default: false,
		visibility: 3,
		user_id: 1,
		group_id: null,
		query_hash: [
			{ condition: 'status', operator: 'is_in', value: ['2'], type: 'default' },
			{
				condition: 'responder_id',
				operator: 'is_in',
				value: ['-1', '0'],
				type: 'default',
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default',
			},
			{
				condition: 'due_by',
				operator: 'due_by_op',
				value: ['1'],
				type: 'default',
			},
		],
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
	},
	{
		id: 7,
		name: 'New & My Open Tickets - Fr Overdue',
		created_at: '2023-01-30T17:47:31+05:30',
		updated_at: '2023-01-30T17:47:31+05:30',
		default: false,
		visibility: 3,
		user_id: 1,
		group_id: null,
		query_hash: [
			{ condition: 'status', operator: 'is_in', value: ['2'], type: 'default' },
			{
				condition: 'responder_id',
				operator: 'is_in',
				value: ['-1', '0'],
				type: 'default',
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default',
			},
			{
				condition: 'fr_due_by',
				operator: 'due_by_op',
				value: ['1'],
				type: 'default',
			},
		],
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
	},
	{
		id: 8,
		name: 'New & My Open Tickets - Fr due today',
		created_at: '2023-01-30T18:50:15+05:30',
		updated_at: '2023-01-30T18:50:15+05:30',
		default: false,
		visibility: 3,
		user_id: 1,
		group_id: null,
		query_hash: [
			{ condition: 'status', operator: 'is_in', value: ['2'], type: 'default' },
			{
				condition: 'responder_id',
				operator: 'is_in',
				value: ['-1', '0'],
				type: 'default',
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default',
			},
			{
				condition: 'fr_due_by',
				operator: 'due_by_op',
				value: ['2'],
				type: 'default',
			},
		],
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
	},
	{
		id: 'spam',
		created_at: '2021-03-07T18:00:28+05:30',
		updated_at: '2021-03-07T18:00:28+05:30',
		name: 'Spam',
		default: true,
		visibility: 3,
		user_id: 1,
		group_id: null,
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
		meta: {
			requester_id: [
				{
					id: 2,
					name: 'Andrea',
				},
			],
		},
	},
	{
		id: 'new_and_my_open',
		created_at: '2021-03-07T18:00:28+05:30',
		updated_at: '2021-03-07T18:00:28+05:30',
		name: 'New and My Open Tickets',
		default: true,
		visibility: 3,
		user_id: 1,
		group_id: null,
		query_hash: [
			{
				condition: 'status',
				operator: 'is_in',
				type: 'default',
				value: [2],
			},
			{
				condition: 'responder_id',
				operator: 'is_in',
				type: 'default',
				value: ['-1', '0'],
			},
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'six_months',
				type: 'default',
			},
			{
				condition: 'lf_department_custom_lookup',
				operator: 'is_in',
				value: [3],
				type: 'default',
				datasource: 5,
			}
		],
		order_by: 'created_at',
		order_type: 'desc',
		per_page: 30,
		meta: {
			requester_id: [
				{
					id: 2,
					name: 'Andrea',
				}
			],
			lf_department_custom_lookup: [
				{
					datasource: 5,
					id: 3,
					value: "Sales Manager",
					workspace: {id: 3, name: 'HR Admin'}
				}
			],
		},
	},
	{
		id: 'all_tickets',
		name: 'All Tickets',
		default: true,
		query_hash: [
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
		id: 'service_requests',
		name: 'Service Requests',
		default: true,
		query_hash: [
			{
				condition: 'ticket_type',
				operator: 'is',
				value: 'Service Request',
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
		id: 'incidents',
		name: 'Incidents',
		default: true,
		query_hash: [
			{
				condition: 'ticket_type',
				operator: 'is',
				value: 'Incident',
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
		id: 'unresolved',
		name: 'All Unresolved Tickets',
		default: true,
		query_hash: [
			{
				condition: 'status',
				operator: 'is_in',
				value: [0],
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
		id: 'monitored_by',
		name: "Tickets I'm Watching",
		default: true,
		query_hash: [
			{
				condition: 'watcher_ids',
				operator: 'is_in',
				value: ['0'],
				type: 'default',
			},
			{
				condition: 'helpdesk_subscriptions.share_type',
				operator: 'is',
				value: 1,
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
		id: 'archived_tickets',
		name: 'Archived',
		default: true,
		query_hash: [
			{
				condition: 'created_at',
				operator: 'is_greater_than',
				value: 'one_year',
				type: 'default',
			},
		],
		order_by: 'created_at',
		order_type: 'desc',
	},
	{
		id: 'requested_by_me',
		name: 'Tickets I Requested',
		default: true,
		query_hash: [
			{
				condition: 'requester_id',
				operator: 'is_in',
				value: [27000000061],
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
		meta: {
			requester_id: [
				{
					deleted: false,
					id: 27000000061,
					name: 'FSAgent1 Star',
				},
			],
		},
	},
	{
		id: 'ticket_shared_with_me',
		name: 'Shared with Me',
		default: true,
		query_hash: [
			{
				condition: 'watcher_ids',
				operator: 'is_in',
				value: ['0'],
				type: 'default',
			},
			{
				condition: 'helpdesk_subscriptions.share_type',
				operator: 'is',
				value: 2,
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
		id: 9,
		name: 'All Tickets with WS = Global',
		default: true,
		query_hash: [
			{
				condition: 'workspace_id',
				operator: 'is',
				type: 'default',
				value: 1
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
		id: 'msp_ticket_advanced_filter',
		name: 'MSP Ticket Advanced Filter',
		default: true,
		query_hash: [
			{
				condition: 'workspace_id',
				operator: 'is',
				type: 'default',
				value: 8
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
		id: 'advanced_multi_select_workspace',
		name: 'Advanced Multi Select Workspace',
		default: true,
		query_hash: undefined,
		advanced_query_hash: {
			all: [
				{
					condition: 'created_at',
					operator: 'in_the_last',
					value: 'six_months',
					type: 'default',
				},
				{
					condition: 'workspace_id',
					operator: 'is_in',
					value: [8, 9],
					type: 'default',
				},
				{
					condition: 'lf_department_custom_lookup',
					operator: 'is_in',
					value: [3],
					type: 'default',
					datasource: 5,
					workspace: {id: 3, name: 'HR Admin'}
				}
			],
		},
		order_by: 'created_at',
		order_type: 'desc',
	},
	{
		id: 'advanced_filter_with_itam_fields',
		name: 'Advanced Filter with ITAM fields',
		default: false,
		query_hash: undefined,
		advanced_query_hash: {
			all: [
				{
					condition: 'status',
					operator: 'is_in',
					value: [
						2
					],
					type: 'default'
				},
				{
					condition: 'associated_itam_category',
					operator: 'is',
					value: 'devices',
					evaluate_on: 'associated_inventory',
					nested_fields: [
						{
							condition: 'associated_itam_devices',
							operator: 'is_in',
							value: [
								22
							],
							type: 'default'
						}
					],
					type: 'default'
				},
				{
					condition: 'impacted_itam_business_services_types',
					operator: 'is_in',
					value: [
						22
					],
					evaluate_on: 'impacted_itam_services',
					type: 'default'
				},
				{
					condition: 'workspace_id',
					operator: 'is_in',
					value: [8],
					type: 'default'
				}
			]
		},
		order_by: 'created_at',
		order_type: 'desc',
		advanced: true
	},
	{
		id: 'filter_with_3_level_nesting',
		name: 'Filter with 3-Level Nesting',
		default: false,
		query_hash: undefined,
		advanced_query_hash: {
			all: [
				{
					condition: 'status',
					operator: 'is_in',
					value: [2],
					type: 'default'
				},
				{
					condition: 'workspace_id',
					operator: 'is_in',
					value: ['1'],
					type: 'default'
				},
				{
					condition: 'category',
					operator: 'is',
					value: 'Hardware',
					evaluate_on: 'ticket',
					nested_fields: [
						{
							condition: 'sub_category',
							operator: 'is',
							value: 'Computer',
							type: 'default'
						},
						{
							condition: 'item_category',
							operator: 'is',
							value: 'Mac',
							type: 'default'
						}
					],
					type: 'default'
				}
			]
		},
		order_by: 'created_at',
		order_type: 'desc',
		advanced: true
	},
	{
		id: 'test_itam_filter_for_serialization',
		name: 'Test ITAM Filter',
		default: false,
		query_hash: undefined,
		advanced_query_hash: {
			all: [
				{
					condition: 'associated_itam_category',
					operator: 'is',
					value: 'devices',
					evaluate_on: 'associated_inventory',
					nested_fields: [
						{
							condition: 'associated_itam_devices',
							operator: 'is_in',
							value: [{ id: 31, text: 'Device 1' }],
							type: 'default'
						}
					],
					type: 'default'
				},
				{
					condition: 'impacted_itam_business_services_types',
					operator: 'is_in',
					value: [{ id: 10, text: 'Business Service Type 1' }],
					evaluate_on: 'impacted_itam_services',
					type: 'default'
				}
			]
		},
		order_by: 'created_at',
		order_type: 'desc',
		advanced: true
	},
	{
		id: 'test_itam_filter_with_device_types',
		name: 'Test ITAM Filter with Device Types',
		default: false,
		query_hash: undefined,
		advanced_query_hash: {
			all: [
				{
					condition: 'associated_itam_category',
					operator: 'is',
					value: 'devices',
					evaluate_on: 'associated_inventory',
					nested_fields: [
						{
							condition: 'associated_itam_device_types',
							operator: 'is_in',
							value: [1, 2, 3],
							type: 'default'
						}
					],
					type: 'default'
				}
			]
		},
		order_by: 'created_at',
		order_type: 'desc',
		advanced: true
	}
];
