export default [
	{
		"default": true,
		"id": "all_alerts",
		"name": "All Alerts",
		"order_by": "updated_at",
		"order_type": "desc",
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [1]
			},
			{
				value: {
					from: '2024-05-27T00:00:00+05:30',
					to: '2024-06-27T00:00:00+05:30',
				},
				condition: 'updated_at',
				operator: 'is',
			},
		]
	},
	{
		"default": true,
		"id": "unresolved",
		"name": "Unresolved Alerts",
		"order_by": "updated_at",
		"order_type": "desc",
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [1]
			},
			{
				"condition": "status",
				"operator": "is_in",
				"value": [
					"open",
					"reopen"
				]
			}
		]
	},
	{
		"default": true,
		"id": "critical_error",
		"name": "Critical & Error Alerts",
		"order_by": "updated_at",
		"order_type": "desc",
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [1]
			},
			{
				"condition": "severity",
				"operator": "is_in",
				"value": [
					"critical",
					"error"
				]
			}
		]
	},
	{
		"default": true,
		"id": "unacknowledged",
		"name": "Unacknowledged Alerts",
		"order_by": "updated_at",
		"order_type": "desc",
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [1]
			},
			{
				"condition": "acknowledged_by",
				"operator": "is_in",
				"value": null
			}
		]
	},
	{
		"default": true,
		"id": "acknowledged_by_me",
		"name": "Acknowledged by me",
		"order_by": "updated_at",
		"order_type": "desc",
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [1]
			},
			{
				"condition": "acknowledged_by",
				"operator": "is_in",
				"value": [1]
			}
		]
	},
	{
		"default": true,
		"id": "archived",
		"name": "Archived Alerts",
		"order_by": "updated_at",
		"order_type": "desc",
		"query_hash": [
			{
				"condition": "workspace_id",
				"operator": "is_in",
				"value": [1]
			},
			{
				"condition": "archived",
				"operator": "is_in",
				"value": true
			}
		]
	}
];
