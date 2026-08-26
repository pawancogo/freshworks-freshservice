module CommonConstants
	CALENDAR_ALL_GROUPS = -1
	ITIL_MODULES =  [:problem, :change, :release]
	SCOPE_MODULES = [:ticket, :problem, :change, :release]
	DASHBOARD_MODULES = [:ticket, :problem, :change, :release, :task, :onboarding, :offboarding, :journey]
	MAX_TICKET_SUBJECT_LEN = 255
	ITIL_TASKABLE_TYPE = ["Itil::Problem", "Itil::Change", "Itil::Release"]
	ATTACH_MODULES = ["Helpdesk::Ticket","Itil::Change","Itil::Problem","Itil::Release"]
	CMDB_MODULES = [:asset, :contract]
	SOLUTION_MODULES = [:solution]
	DATA_RETENTION_WINDOW = 34
	VIEW_PRIVILEGE_MAPPING = { ticket: :manage_tickets, problem: :view_problems, change: :view_changes, adm_bsm_ag: :view_adm_bsm_ag, adm_bsm_bs: :view_adm_bsm_bs,
														 release: :view_releases, asset: :view_ci, solution: :view_solutions,
														 contract: :view_contracts, journey_request: :view_journey_requests
	}.freeze
	ALL_SCOPE_MODULES = VIEW_PRIVILEGE_MAPPING.keys.freeze
	WORKSPACE_SCOPE_PRIVILEGE_MAPPING = {
		purchase_order: :view_purchase_orders,
		alerts: :view_alerts,
		software: :view_ci
	}
	# DON'T CHANGE the POD_REGION_MAPINGS hash VALUES as this is being used by Freshid Team in case of omnibar load
	POD_REGION_MAPPINGS = { "us-east-1" => "us", "eu-central-1" => "eu", "ap-southeast-2" => "au", "ap-south-1" => "in", "me-central-1" => "me", "eu-north-1" => "eun" }.freeze
	ISO_DATE_REGEX = /^\d{4}-\d{2}-\d{2}$/
	DATE_TIME_REGEX =/^\d{4}-\d{2}-\d{2}/
	CHECK_BOX_VAL = ['true','false'].freeze
	
	POD_NAME_REGION_MAP = { 
		"podapsoutheast2" => "au",
		"podeuwest1"      => "eu",
		"podeucentral1"   => "euc",
		"podapsouth1"     => "ind",
		"poduseast1"      => "us",
		"podmecentral1"   => "mec",
		"podeunorth1"     => "eun"
	}.freeze


 	#FINDER CONSTANTS
	FIELD_TYPES_BY_ID = { 1 => :custom_field, 2 => :category_field}.freeze
	FIELD_TYPES_BY_NAME = FIELD_TYPES_BY_ID.invert

	ALLOWED_FINDER_PARAMS = [:field_type, :field_id, :search_params, :page, :parent_id, :level, :parent_name, :parent_field_id, :ignore_default]
	STRING_FINDER_PARAMS = [:search_params,:parent_name]
        WORKLOAD_MANAGEMENT_USER_ROLE = [ "Workload Agent", "Workload Supervisor" ]
	def self.data_retention_date(date=Date.today)
		date += ((DATA_RETENTION_WINDOW - date.wday) + ((date.wday / 5) * 7)).days # determine the next 30 days when it should be removed
	end

	EXPORT_FILTER_STATES = {
		problem: { created_at: "created_time", closed_at: "closed_time" },
		change: { created_at: "created_time", closed_at: "closed_time" },
		release: { created_at: "created_time", completed_at: "completed_time" }
	}
end
