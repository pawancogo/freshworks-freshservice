export default [
	{
		name: 'task',
		label: 'task',
		multilevel: true,
		choices: [
			{
				name: 'taskable_type',
				label: 'Parent Type',
				field_type: 'default',
				dom_type: 'dropdown',
				choices: {
					5: 'ticket',
					6: 'change',
					7: 'problem',
					8: 'release',
				},
			},
			{
				name: 'owner_id',
				label: 'Agent',
				field_type: 'default',
				dom_type: 'dropdown',
				choices: [],
			},
			{
				name: 'group_id',
				label: 'Group',
				field_type: 'default',
				dom_type: 'dropdown',
				choices: [],
			},
			{
				name: 'status',
				label: 'Status',
				field_type: 'default',
				dom_type: 'dropdown',
				choices: {
					"1": "Open",
                    "2": "In Progress",
                    "3": "Completed",
                    "4": "Blocked"
				},
			},
			{
				name: 'due_date',
				label: 'Due by',
				field_type: 'default',
				dom_type: 'date',
				choices: {},
			},
			{
				name: 'planned_start_date',
				label: 'Planned Start Date',
				field_type: 'default',
				dom_type: 'date',
				choices: {},
			},
			{
				name: 'planned_end_date',
				label: 'Planned End Date',
				field_type: 'default',
				dom_type: 'date',
				choices: {},
			},
		],
	}
]
