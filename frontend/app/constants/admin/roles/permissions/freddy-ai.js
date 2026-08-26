const CO_PILOT_PERMISSIONS = [
	{
		dom_type: "check_box",
		id: "freddy_co_pilot",
		class: "nested",
		info_message: true,
		children: [
		{
			dom_type: "check_box",
			id: "ticket_summary_generator"
		},
		{
			dom_type: "check_box",
			id: "resolution_notes_generator",
			label: "resolution_note_generator"
		},
		{
			dom_type: "check_box",
			id: "ai_solution_article_generator"
		},
		{
			dom_type: "check_box",
			id: "ai_writing_assistant"
		},
		{
			dom_type: "check_box",
			id: "reply_suggester"
		},
		{
			dom_type: "check_box",
			id: "ticket_field_suggester"
		},
		{
			dom_type: "check_box",
			id: "similar_incident_suggester",
			label: "similar_ticket_suggester",
			exclude_for_cloud_types: ["ESM"]
		},
		{
			dom_type: "check_box",
			id: "initiating_change_suggester",
			label: "initiating_change_suggester",
			exclude_for_cloud_types: ["ESM"]
		},
		{
			dom_type: "check_box",
			id: "freddy_post_incident_report",
			label: "freddy_post_incident_report",
			exclude_for_cloud_types: ["ESM"]
		},
		{
			dom_type: 'check_box',
			id: 'freddy_testcase_generator',
			exclude_for_cloud_types: ["ESM"]
		},
		{
			dom_type: 'check_box',
			id: 'survey_assist',
			temp_feature: 'csat_survey_serv',
		}]
	},
	{
		dom_type: "check_box",
		id: "ai_freddy_insights",
		info_message: true,
		exclude_for_cloud_types: ["ESM"]
	}
];

const FREDDY_AI = {
	id: "freddy_ai",
	info_banner: true,
	children: CO_PILOT_PERMISSIONS,
	conditionalPermissions: (permission, account) => {
		const hasFreddyFeatures = account.showFreddyAIRoles && account.freddyCopilotLicenseCount;
		if (account.hasFreddyMigrationEnterpriseAddon) {
			const FREDDY_GRANDFATHERING_PERMISSIONS = ["ticket_field_suggester" ,"similar_incident_suggester"];
			permission.children[0].children.forEach(privilege => {
				if (FREDDY_GRANDFATHERING_PERMISSIONS.includes(privilege.id)) {
					privilege.independent_privilege = true;
				}
			})
		}
		/**
		 * Even if the account does not have freddy features,
		 * we need to show the freddy insights privilege if the account has the new freddy insights feature enabled
		**/
		if(!hasFreddyFeatures && account.hasFreddyConfig('freddy_insights_feature')) {
			permission.children = permission.children.filter(privilege => privilege.id === 'ai_freddy_insights');
		}
	}
};

export {
	FREDDY_AI
}
