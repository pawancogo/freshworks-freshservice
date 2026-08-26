export default [
	{
		id: "my_board",
		name: "My Board",
		module_type: 1,
		default: false,
		editable: true,
		visibility: 3,
		user_id: null,
		group_id: null,
		query_hash: [
	 		{condition: "responder_id", operator: "is_in", value: ["-1", "0"], type: "default"},
	 		{condition: "created_at", operator: "is_greater_than", value: "six_months", type: "default"}
		],
		order_by: "created_at",
		order_type: "desc",
		column_type: 1,
		wip_limit: [],
		column_order: [],
		meta: {
			column_mappings: [
				{
					id: 2,
					name: "Open"
				},
				{
					id: 3,
					name: "Pending"
				},
				{
					id: 4,
					name: "Resolved"
				},
				{
					id: 5,
					name: "Closed"
				}
			]
		}
	},
	{
		id: 2,
		name: "Unassigned Ticket Filter",
		module_type: 1,
		default: false,
		editable: true,
		visibility: 1,
		user_id: 1,
		group_id: null,
		query_hash: [
			{
				condition: "responder_id",
				operator: "is_in",
				value: [
					"-1"
				],
				type: "default"
			}
		],
		order_by: "created_at",
		order_type: "desc",
		column_type: 1,
		wip_limit: [
			{
				column_type_id: 3,
				limit: 1
			}
		],
		column_order: [
			2,
			3,
			4,
			5
		],
		meta: {
			column_mappings: [
				{
					id: 2,
					name: "Open"
				},
				{
					id: 3,
					name: "Pending"
				},
				{
					id: 4,
					name: "Resolved"
				},
				{
					id: 5,
					name: "Closed"
				}
			]
		}
	},
	{
    id: 3,
		name: "Due Today Board",
    module_type: 1,
    default: false,
    editable: true,
    visibility: 3,
    user_id: 1,
    group_id: null,
    query_hash: [
      {
        condition: "responder_id",
        operator: "is_in",
        value: [
          "-1"
        ],
        type: "default"
      },
      {
        condition: "due_by",
        operator: "due_by_op",
        value: [
          2
        ],
        type: "default"
      }
    ],
    order_by: "created_at",
    order_type: "desc",
    column_type: 1,
    wip_limit: [],
    column_order: [
      3,
      2,
      4,
      5,
    ],
    meta: {
      column_mappings: [
        {
          id: 2,
          name: "Open"
        },
        {
          id: 3,
          name: "Pending"
        },
        {
          id: 4,
          name: "Resolved"
        },
        {
          id: 5,
          name: "Closed"
        }
      ]
    }
  },
	{
		id: 4,
		name: "Custom Sort Board",
		custom_sort: true,
		module_type: 1,
		default: false,
		editable: true,
		visibility: 3,
		user_id: 1,
		group_id: null,
		query_hash: [
			{
				condition: "responder_id",
				operator: "is_in",
				value: [
					"-1"
				],
				type: "default"
			},
			{
				condition: "due_by",
				operator: "due_by_op",
				value: [
					2
				],
				type: "default"
			}
		],
		order_by: "created_at",
		order_type: "desc",
		column_type: 1,
		wip_limit: [],
		column_order: [
			3,
			2,
			4,
			5,
		],
		meta: {
			column_mappings: [
				{
					id: 2,
					name: "Open"
				},
				{
					id: 3,
					name: "Pending"
				},
				{
					id: 4,
					name: "Resolved"
				},
				{
					id: 5,
					name: "Closed"
				}
			]
		}
	}
];
