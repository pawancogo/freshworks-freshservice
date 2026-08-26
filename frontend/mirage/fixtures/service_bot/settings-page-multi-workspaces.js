export default [
	{
		auth_required: true,
		workspaces: [
			{
				name: 'Workspace 1',
				id: 'workspace1',
				customize_url: 'https://workspace1.slack.com/',
				uninstall_in_progress: false,
				feature_configs: [
					{
						name: "virtual_agent",
						configs: {
							virtual_agent: true,
							ml_suggestions: true,
							legacy_va_customer: true,
							opt_for_advance_va: false,
							testing_mode: false
						}
					},
					{
						name: "collaborate",
						configs: {
							enabled: true,
							allow_channel_creation: true
						}
					},
					{
						name: "oncall_scheduling",
						configs: null
					}
				]
			}
		],
		installed: true,
		virtual_agent_with_esm: true,
		name: 'slack'
	}
];
