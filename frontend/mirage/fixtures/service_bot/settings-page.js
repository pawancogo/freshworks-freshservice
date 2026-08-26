export default [
	{
		auth_required: true,
		feature_configs: [
			{
				name: "virtual_agent",
				configs: {
					ml_suggestions: true,
					legacy_va_customer: true,
					opt_for_advance_va: false,
					testing_mode: false,
					whitelisted_groups: []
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
		],
		installed: true,
		virtual_agent_with_esm: true,
		ai_agent_deployed: false,
		name: "msteams"
	},
	{
		auth_required: true,
		feature_configs: [
			{
				name: "virtual_agent",
				configs: {
					virtual_agent: true,
					legacy_va_customer: false,
					opt_for_advance_va: false
				}
			},
			{
				name: "collaborate",
				configs: {
					enabled: true,
				}
			},
			{
				name: "oncall_scheduling",
				configs: null
			}
		],
		installed: true,
		customize_url: "/dummy-customize-url",
		virtual_agent_with_esm: true,
		ai_agent_deployed: false,
		name: "slack"
	},
	{
		feature_configs: [
			{
				name: "virtual_agent",
				configs: {
					virtual_agent: true,
					legacy_va_customer: true,
					opt_for_advance_va: true,
					mandate_business_rules: true,
					testing_mode: false,
					notifications: {
						ticket_status_change: true,
						ticket_reply: true,
						sr_approval: true,
						change_approval: true
					}
				}
			}
		],
		installed: true,
		customize_url: "/dummy-gchat-customize-url",
		virtual_agent_with_esm: true,
		ai_agent_deployed: false,
		name: "gchat"
	}
]