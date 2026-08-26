export default {
	"auth_required": false,
	"msteams_rsc_supported": true,
	"feature_configs": [
			{
					"name": "virtual_agent",
					"configs": {
							"agent_updated": true,
							"reply_added": false,
							"note_added": true,
							"status_or_priority_changed": true,
							"group_updated": true,
							"service_request": true,
							"agent_change_approval": true,
							"requester_ticket_reply_added": false,
							"requester_ticket_resolved": true,
							"requester_service_request_approval": true,
							"requester_change_approval": true,
							"ml_suggestions": true,
							"mandate_business_rules": true
					}
			},
			{
					"name": "collaborate",
					"configs": {
							"enabled": true,
							"allow_channel_creation": true
					}
			},
			{
					"name": "oncall_scheduling",
					"configs": null
			}
	],
	"uninstall_in_progress": false,
	"installed": true,
	"virtual_agent_with_esm": true,
	"ai_agent_deployed": false
}
