export default {
	portals: [
		{
			id: 1,
			name: 'ABC Portal',
			description: 'NOT MAIN PORTAL',
			portal_url: 'mainportal.account.com',
			main_portal: '1',
			workspace_count: 1,
			workspace_ids: [1],
			workspaces: [
				{
					id: 1,
					name: 'Test 1',
				},
			],
		},
		{
			id: 2,
			name: 'Amcorp remote ltd.',
			description: 'NOT MAIN PORTAL',
			portal_url: 'amcorp.account.com',
			main_portal: '0',
			workspace_count: 2,
			workspace_ids: [1],
			workspaces: [
				{
					id: 1,
					name: 'Test 1',
				},
			],
		},
	],
	meta: {
		current: 1,
		prev: null,
		last: 1,
		total_count: 0,
		next: null,
	},
};
