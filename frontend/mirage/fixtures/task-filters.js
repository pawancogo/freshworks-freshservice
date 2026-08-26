export default [
	{
		"id": "my_tasks",
		"name": "My Tasks",
		"default": true,
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "owner_id",
				"operator": "is_in",
				"value": [
					"0"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "taskable_type",
				"operator": "is_in",
				"value": [
					"0"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "created_at",
				"operator": "is_greater_than",
				"value": "six_months",
				"ff_name": "default",
				"type": "default"
			}
		],
		"order_by": "created_at",
		"order_type": "desc"
	},
	{
		"id": "my_group_tasks",
		"name": "My Group Tasks",
		"default": true,
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "group_id",
				"operator": "is_in",
				"value": [
					"0"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "taskable_type",
				"operator": "is_in",
				"value": [
					"0"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "created_at",
				"operator": "is_greater_than",
				"value": "six_months",
				"ff_name": "default",
				"type": "default"
			}
		],
		"order_by": "created_at",
		"order_type": "desc"
	},
	{
		"id": "my_ticket_tasks",
		"name": "Tasks on my Tickets",
		"default": true,
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "taskable_type",
				"operator": "is_in",
				"value": [
					"5"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_owner_id",
				"operator": "is_in",
				"value": [
					"0"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "created_at",
				"operator": "is_greater_than",
				"value": "six_months",
				"ff_name": "default",
				"type": "default"
			}
		],
		"order_by": "created_at",
		"order_type": "desc"
	},
	{
		"id": "my_problem_tasks",
		"name": "Tasks on my problems",
		"default": true,
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "taskable_type",
				"operator": "is_in",
				"value": [
					"7"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_owner_id",
				"operator": "is_in",
				"value": [
					"0"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "created_at",
				"operator": "is_greater_than",
				"value": "six_months",
				"ff_name": "default",
				"type": "default"
			}
		],
		"order_by": "created_at",
		"order_type": "desc"
	},
	{
		"id": "my_change_tasks",
		"name": "Tasks on my Changes",
		"default": true,
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "taskable_type",
				"operator": "is_in",
				"value": [
					"6"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_owner_id",
				"operator": "is_in",
				"value": [
					"0"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "created_at",
				"operator": "is_greater_than",
				"value": "six_months",
				"ff_name": "default",
				"type": "default"
			}
		],
		"order_by": "created_at",
		"order_type": "desc"
	},
	{
		"id": "my_release_tasks",
		"name": "Tasks on my Releases",
		"default": true,
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "taskable_type",
				"operator": "is_in",
				"value": [
					"8"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_owner_id",
				"operator": "is_in",
				"value": [
					"0"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "created_at",
				"operator": "is_greater_than",
				"value": "six_months",
				"ff_name": "default",
				"type": "default"
			}
		],
		"order_by": "created_at",
		"order_type": "desc"
	},
	{
		"id": "all_ticket_tasks",
		"name": "All Tickets Tasks",
		"default": true,
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "taskable_type",
				"operator": "is_in",
				"value": [
					"5"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "created_at",
				"operator": "is_greater_than",
				"value": "six_months",
				"ff_name": "default",
				"type": "default"
			}
		],
		"order_by": "created_at",
		"order_type": "desc"
	},
	{
		"id": "all_problem_tasks",
		"name": "All Problems Tasks",
		"default": true,
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "taskable_type",
				"operator": "is_in",
				"value": [
					"7"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "created_at",
				"operator": "is_greater_than",
				"value": "six_months",
				"ff_name": "default",
				"type": "default"
			}
		],
		"order_by": "created_at",
		"order_type": "desc"
	},
	{
		"id": "all_change_tasks",
		"name": "All Changes Tasks",
		"default": true,
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "taskable_type",
				"operator": "is_in",
				"value": [
					"6"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "created_at",
				"operator": "is_greater_than",
				"value": "six_months",
				"ff_name": "default",
				"type": "default"
			}
		],
		"order_by": "created_at",
		"order_type": "desc"
	},
	{
		"id": "all_release_tasks",
		"name": "All Releases Tasks",
		"default": true,
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "parent_workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "taskable_type",
				"operator": "is_in",
				"value": [
					"8"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "created_at",
				"operator": "is_greater_than",
				"value": "six_months",
				"ff_name": "default",
				"type": "default"
			}
		],
		"order_by": "created_at",
		"order_type": "desc"
	},
	{
		"id": "100",
		"name": "Custom My Tasks",
		"default": false,
		"visibility": "1",
		"user_id": "1",
		"group_id": null,
		"query_hash": [
			{
				"condition": "parent_workspace_id",
				"operator": "is_in",
				"value": [
					"1"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "owner_id",
				"operator": "is_in",
				"value": [
					"0"
				],
				"ff_name": "default",
				"type": "default"
			},
			{
				"condition": "taskable_type",
				"operator": "is_in",
				"value": [
					"0"
				],
				"ff_name": "default",
				"type": "default"
			}
		],
		"order_by": "created_at",
		"order_type": "desc"
	},
];
