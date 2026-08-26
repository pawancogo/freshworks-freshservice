export default [
	{
		components: [],
		id: 6729,
		name: 'Impacted service 1',
		position: 1,
		settings: {
			start_date: '2023-07-14T11:07:48.916Z',
			external_id: 682,
			uptime_history: true,
			external_display_id: 682,
		},
		status: 30,
		type: 1,
	},
  {
		id: 1,
		service: {
			id: 3275,
			name: 'sample',
			display_id: 45,
			agent_id: 21,
			user_id: 28,
			created_at: '2022-09-15T13:04:11+05:30',
			updated_at: '2022-09-26T15:20:12+05:30',
			department_name: null,
			location_name: null,
			impact: 'low',
			asset_type: 'Services',
			user_name: 'testuser2',
			group_id: 65,
			health: 'Needs Attention',
		}
	},
	{
		components: [
			{
				components: [],
				id: 7366,
				name: 'service component',
				position: 1,
				settings: {
					start_date: '2023-07-29T13:11:27.925Z',
					external_id: 678,
					uptime_history: true,
					external_display_id: 678,
				},
				status: 1,
				type: 1,
			},
		],
		id: 7365,
		name: 'Impacted service 2',
		position: 6,
		settings: {
			expand_on_load: false,
			uptime_history: true,
		},
		status: 1,
		type: 2,
	},
];
