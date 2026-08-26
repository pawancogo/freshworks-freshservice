export default [
	{
		"name": "type",
		"description": "Type",
		"id": 1,
		"label": "Type",
		"position": 1,
		"choices": [
			{
				"id": 0,
				"value": "Ticket"
			},
			{
				"id": 1,
				"value": "Simple Task"
			},
			{
				"id": 2,
				"value": "Form Task"
			},
			{
				"id": 3,
				"value": "Email"
			}
		],
		"field_type": "default_multiselect_dropdown"
	},
	{
		"name": "assignee_id",
		"description": "Assigned to",
		"id": 2,
		"label": "Assigned to",
		"position": 2,
		"choices": [],
		"field_type": "default_requester"
	},
	{
		"name": "status",
		"description": "Status",
		"id": 3,
		"label": "Status",
		"position": 3,
		"choices": [
			{
				"id": 0,
				"value": "To Be Initiated"
			},
			{
				"id": 1,
				"value": "In Progress"
			},
			{
				"id": 2,
				"value": "Completed"
			},
			{
				"id": 4,
				"value": "Skipped"
			},
			{
				"id": 6,
				"value": "Cancelled"
			},
			{
				"id": 7,
				"value": "Failed"
			}
		],
		"field_type": "default_multiselect_dropdown"
	},
	{
		"name": "state",
		"description": "State",
		"id": 4,
		"label": "State",
		"position": 4,
		"choices": [
			{
				"id": 1,
				"value": "Almost Due"
			},
			{
				"id": 2,
				"value": "Over Due"
			}
		],
		"field_type": "default_multiselect_dropdown"
	},
	{
		"name": "due_date",
		"description": "Due Date",
		"id": 5,
		"label": "Due Date",
		"position": 5,
		"choices": [],
		"field_type": "default_dependent_date_range"
	}
];