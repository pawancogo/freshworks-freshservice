export default {
  "uninstall_in_progress": false,
  "upgrade_available": true,
  "installed": true,
  "feature_configs": [
    {
      "name": "virtual_agent",
      "configs": {
        "auto_incident_creation": true,
        "mandate_business_rules": false,
        "notifications": {
          "ticket_status_change": false,
          "ticket_reply": false,
          "sr_approval": false,
          "change_approval": false
        },
        "workspace_name": "company2",
        "virtual_agent": true,
        "whitelisted_groups": [
          { "id": 1, "channel_id": "123", "channel_name": "Channel 1" },
          { "id": 2, "channel_id": "234", "channel_name": "Channel 2" }
        ]
      }
    },
    {
      "name": "collaboration",
      "configs": {
        "enabled": true
      }
    }
  ],
  "ai_agent_deployed": false
}
