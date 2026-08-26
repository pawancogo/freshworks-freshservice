module Enrichment::Constant
	
	ACTIVITY_SERVICE_NAME = :freshservice
	ML = :ml

	DONT_CARE_VALUE = "*".freeze

	AUTOMATION_NAME_BY_TYPES = {
		1 => "Dispatch'r",
		2 => "Scenario Automation",
		3 => "Supervisor",
		4 => "Observer",
		5 => "Problem Observer",
		14 => "Ticket Workflow",
		15 => "Problem Workflow",
		16 => "Change Workflow",
 	 	17 => "Release Workflow",
		18 => "Task Workflow",
		19 => 'Asset Workflow',
		20 => 'Alert Workflow'
		 # 101 => 'Freddy (used in Alert correlation)'
	}.freeze

	USER_TYPE = 0
	DISCOVERY_TYPE = 100

	EVENTS = [:create,:update,:delete].freeze

	NONE = "none".freeze

	MODIFIED_FIELD = "modified field".freeze

	FORMULA_FIELD_FLAG = "_formula".freeze

	MS_FIELD_SETTER = %w(update_to_ms add_to_ms remove_from_ms)

	MAX_DESC_LIMIT = 10000
	CHANGE_SEND_EMAIL = %i(users cc_emails agent_groups requester_groups cabs external_emails)
	TICKET_SEND_EMAIL = %w(users cc_emails agent_groups requester_groups external_emails)
	CUSTOM_PARAGRAPH = "custom_paragraph".freeze
	UPDATE_LOGGER = "Db_update_during_privileges_changes"
end
