module Itil::RolesConstants

	IT_AGENT_ROLE_NAME = 'IT Agent'.freeze
	IT_SUPERVISOR_ROLE_NAME = 'IT Supervisor'.freeze
	SD_AGENT = 'SD Agent'
	WORKSPACE_ADMIN_ROLE_NAME = 'Workspace Admin'.freeze
	TECHNICAL_SUPERVISOR = 'Technical Supervisor'
	BUSINESS_AGENT_ROLE_NAME = 'Business Agent'.freeze
	CHANGE_MANAGER_ROLE_NAME = 'Change Manager'.freeze
	B_TEAM_SUPERVISOR = 'Business Team Supervisor'
	ONBOARDING_SUPERVISOR = 'Onboarding Supervisor'
	OFFBOARDING_SUPERVISOR = 'Offboarding Supervisor'
	OFFBOARDING_SUPERVISOR_DESCRIPTION = 'Can view all Offboarding Requests'.freeze
	FREDDY_AI_ROLE_NAME = 'Freddy Copilot'.freeze
	FREDDY_INSIGHTS_ROLE_NAME = 'Freddy Insights'.freeze
	FREDDY_LEGACY_ROLE_NAME = 'Intelligent Suggesters'.freeze
	ACCOUNT_ADMIN = 'Account Admin'.freeze
	JOURNEY_ADMIN = 'Journey Admin'.freeze
	JOURNEY_REQ_OWNER = 'Journey Request Owner'.freeze
	JOURNEY_REQ_SUPERVISOR = 'Journey Request Supervisor'.freeze
	EXECUTIVE_INSIGHTS_ROLE_NAME = 'Executive Insights'.freeze
	GENERATE_DOC_GEN_PRIVILEGE = [:generate_view_docs, :view_requested_document, :generate_requested_document, :delete_requested_document]
	RESTRICTED_DOC_GEN_PRIVILEGE = [:generate_view_restricted_docs]
	ALL_DOC_GEN_PRIVILEGE = [:generate_view_docs, :generate_view_restricted_docs]
	CHECKLIST_TEMPLATE_PRIVILEGES = [
		:view_checklist_template,
		:create_checklist_template,
		:edit_checklist_template,
		:delete_checklist_template,
		:manage_checklist_template_mappings
	].freeze

	JOURNEY_ROLE_NAMES = [JOURNEY_ADMIN, JOURNEY_REQ_OWNER, JOURNEY_REQ_SUPERVISOR].freeze
	ROLE_TYPES = %w[admin_and_data admin data].freeze
	FID_ROLE_TYPES = { admin: 'ADMIN', agent: 'AGENT' }.freeze

	RESTRICTED_ROLE_NAMES = [FREDDY_INSIGHTS_ROLE_NAME, FREDDY_AI_ROLE_NAME, EXECUTIVE_INSIGHTS_ROLE_NAME].freeze

	SERVERLESS_ROLE_TYPES = {admin_and_data: "admin_and_agent", data: "agent"}.freeze

	ACCOUNT_ADMIN_REPORT_PRIVILEGES = REPORT_PRIVILEGES.keys.deep_freeze

	ADMINISTRATOR_REPORT_PRIVILEGES = ACCOUNT_ADMIN_REPORT_PRIVILEGES

	ACCOUNT_ADMIN_ESM_REPORT_PRIVILEGES = [
		:analytics_view_users,
		:analytics_edit_users,
		:analytics_manage_users,
		:analytics_view_groups,
		:analytics_edit_groups,
		:analytics_manage_groups,
		:analytics_view_departments,
		:analytics_edit_departments,
		:analytics_manage_departments,
		:analytics_view_orchestration,
		:analytics_edit_orchestration,
		:analytics_manage_orchestration,
		:analytics_view_virtual_agent,
		:analytics_edit_virtual_agent,
		:analytics_manage_virtual_agent,
		:analytics_view_oncall,
		:analytics_edit_oncall,
		:analytics_manage_oncall,
		:analytics_view_kbase,
		:analytics_edit_kbase,
		:analytics_manage_kbase,
		:analytics_view_freddy_ai_agent,
		:analytics_edit_freddy_ai_agent,
		:analytics_manage_freddy_ai_agent,
		:analytics_view_copilot,
		:analytics_edit_copilot,
		:analytics_manage_copilot,
		:analytics_view_workspace,
		:analytics_edit_workspace,
		:analytics_manage_workspace,
		:analytics_view_time_off,
		:analytics_edit_time_off,
		:analytics_manage_time_off
	].freeze

	# Change risk admin privileges by category (source of truth); flattened form used in ACCOUNT_ADMIN_ESM, WORKSPACE_ADMIN_PRIVILEGES, etc.
	CHANGE_RISK_PRIVILEGES = {
		policies: %w[
			view_change_risk_policies
			create_change_risk_policies
			edit_change_risk_policies
			delete_change_risk_policies
		].freeze,
		profiles: %w[
			view_change_risk_profiles
			create_change_risk_profiles
			edit_change_risk_profiles
			delete_change_risk_profiles
		].freeze,
		threshold: %w[
			view_change_risk_level
			edit_change_risk_level
		].freeze,
		survey: %w[
			view_change_risk_survey
			create_change_risk_survey
			edit_change_risk_survey
			delete_change_risk_survey
		].freeze
	}.freeze

	CHANGE_RISK_ADMIN_PRIVILEGES = CHANGE_RISK_PRIVILEGES.values.flatten.map(&:to_sym).freeze

	CHANGE_RISK_SURVEY_IT_AGENT_PRIVILEGES_SYM = %i[
		cr_survey_ask_expert
		cr_survey_fill_for_others
		cr_survey_manage_settings
	].freeze

	# Agent (change module) privileges for change risk survey - included in IT_SUPERVISOR and CHANGE_MANAGER by default
	CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_SYM = CHANGE_RISK_SURVEY_IT_AGENT_PRIVILEGES_SYM + %i[
		cr_survey_cancel_requested
		cr_survey_retrigger
	].freeze

	ACCOUNT_ADMIN_ESM = ACCOUNT_ADMIN_ESM_REPORT_PRIVILEGES + CHECKLIST_TEMPLATE_PRIVILEGES + [
		:view_admin,
		:manage_workspace,
		:view_agents,
		:manage_agents,
		:delete_agent,
		:view_roles,
		:manage_roles,
		:export_agents,
		:assume_agent_identity,
		:manage_agent_skills,
		:manage_agent_load,
		:manage_agent_workschedule,
		:request_for_absence_for_someone_else,
		:manage_canned_responses,
		:manage_dispatch_rules,
		:manage_alert_workflows,
		:manage_supervisor_rules,
		:manage_scenario_automation_rules,
		:manage_email_settings,
		:manage_ticket_templates,
		:manage_change_templates,
		:manage_pir_templates,
		:delete_meeting,
		:manage_configuration_settings,
		:manage_department,
		:view_department,
		:delete_department,
		:edit_service_catalog,
		:delete_service_catalog,
		:delete_service_item_fields,
		:manage_change_lifecycle,
		:manage_closure_rules,
		:schedule_tickets,
		:view_schedules,
		:manage_schedules,
		:override_shifts,
		:manage_agent_availability,
		:manage_all_projects,
		:manage_fields_and_tags,
		:manage_business_calendars_and_sla_policies,
		:manage_customer_satisfaction_surveys,
		:view_surveys,
		:create_surveys,
		:edit_surveys,
		:delete_surveys,
		:view_triggers,
		:create_triggers,
		:edit_triggers,
		:delete_triggers,
		:configure_gamification,
		:manage_sandbox,
		:manage_credentials,
		:manage_audit_logs,
		:configure_alert_management,
		:configure_service_health,
		:configure_financial_management,
		:view_contacts,
		:export_contacts,
		:manage_contacts,
		:assume_contact_identity,
		:delete_contact,
		:admin_tasks,
		:manage_account,
		:manage_solutions,
		:view_itil_advanced_reports,
		:manage_status_page_configs,
		:freddy_insights,
		:upsert_status_page_maintenances,
		:delete_status_page_maintenances,
		:manage_team_dashboards,
		:create_shared_fields,
		:edit_shared_fields,
		:delete_shared_fields,
		:view_workspace,
		:view_locations,
		:manage_locations,
		:view_assignment_policies,
    :create_assignment_policies,
    :edit_assignment_policies,
    :delete_assignment_policies,
		:manage_bulk_import,
		:view_entities,
		:manage_entities,
		*CHANGE_RISK_ADMIN_PRIVILEGES
	].freeze

	SUPERVISOR_REPORT_PRIVILEGES = [
			:analytics_view_tickets,
			:analytics_edit_tickets,
			:analytics_manage_tickets,
			:analytics_view_problems,
			:analytics_edit_problems,
			:analytics_manage_problems,
			:analytics_view_assets,
			:analytics_edit_assets,
			:analytics_manage_assets,
			:analytics_view_tasks,
			:analytics_edit_tasks,
			:analytics_manage_tasks,
			:analytics_view_timesheets,
			:analytics_edit_timesheets,
			:analytics_view_software,
			:analytics_edit_software,
			:analytics_manage_software,
			:analytics_view_onboarding_requests,
			:analytics_edit_onboarding_requests,
			:analytics_manage_onboarding_requests,
			:analytics_view_offboarding_requests,
			:analytics_edit_offboarding_requests,
			:analytics_manage_offboarding_requests,
			:analytics_view_services,
			:analytics_edit_services,
			:analytics_manage_services
	].freeze

	AGENT_REPORT_PRIVILEGES = [].freeze

	PROBLEM_MANAGER_REPORT_PRIVILEGES = [
			:analytics_view_tickets,
			:analytics_edit_tickets,
			:analytics_manage_tickets,
			:analytics_view_problems,
			:analytics_edit_problems,
			:analytics_manage_problems,
			:analytics_view_changes,
			:analytics_view_assets,
			:analytics_edit_assets,
			:analytics_manage_assets,
			:analytics_view_tasks,
			:analytics_edit_tasks,
			:analytics_manage_tasks,
			:analytics_view_timesheets,
			:analytics_edit_timesheets,
			:analytics_manage_timesheets,
			:analytics_view_services,
			:analytics_view_survey_responses,
			:analytics_edit_survey_responses,
			:analytics_manage_survey_responses
	].freeze

	CHANGE_MANAGER_REPORT_PRIVILEGES = [
			:analytics_view_tickets,
			:analytics_edit_tickets,
			:analytics_manage_tickets,
			:analytics_view_problems,
			:analytics_edit_problems,
			:analytics_manage_problems,
			:analytics_view_changes,
			:analytics_edit_changes,
			:analytics_manage_changes,
			:analytics_view_releases,
			:analytics_edit_releases,
			:analytics_manage_releases,
			:analytics_view_assets,
			:analytics_edit_assets,
			:analytics_manage_assets,
			:analytics_view_tasks,
			:analytics_edit_tasks,
			:analytics_manage_tasks,
			:analytics_view_timesheets,
			:analytics_edit_timesheets,
			:analytics_manage_timesheets,
			:analytics_view_services,
			:analytics_view_survey_responses,
			:analytics_edit_survey_responses,
			:analytics_manage_survey_responses
	].freeze

	RELEASE_MANAGER_REPORT_PRIVILEGES = [
			:analytics_view_tickets,
			:analytics_edit_tickets,
			:analytics_manage_tickets,
			:analytics_view_changes,
			:analytics_edit_changes,
			:analytics_manage_changes,
			:analytics_view_releases,
			:analytics_edit_releases,
			:analytics_manage_releases,
			:analytics_view_assets,
			:analytics_edit_assets,
			:analytics_manage_assets,
			:analytics_view_tasks,
			:analytics_edit_tasks,
			:analytics_manage_tasks,
			:analytics_view_timesheets,
			:analytics_edit_timesheets,
			:analytics_manage_timesheets,
			:analytics_view_software,
			:analytics_edit_software,
			:analytics_manage_software,
			:analytics_view_services,
			:analytics_view_survey_responses,
			:analytics_edit_survey_responses,
			:analytics_manage_survey_responses
	].freeze

	CMDB_ADMIN_REPORT_PRIVILEGES = [
			:analytics_view_assets,
			:analytics_edit_assets,
			:analytics_manage_assets,
			:analytics_view_tasks,
			:analytics_view_contracts,
			:analytics_edit_contracts,
			:analytics_manage_contracts,
			:analytics_view_software,
			:analytics_edit_software,
			:analytics_manage_software,
			:analytics_view_services
	].freeze

	IT_OPS_AGENT_REPORT_PRIVILEGES = [
			:analytics_view_alerts,
			:analytics_edit_alerts,
			:analytics_manage_alerts,
			:analytics_view_services,
			:analytics_edit_services,
			:analytics_manage_services
	].freeze

	CONTRACT_MANAGER_REPORT_PRIVILEGES = [
		:analytics_view_contracts,
		:analytics_edit_contracts,
		:analytics_manage_contracts
	].freeze

	BUSINESS_TEAM_SUPERVISOR_REPORT_PRIVILEGES = [
		:analytics_view_timesheets,
		:analytics_edit_timesheets,
		:analytics_manage_timesheets,
		:analytics_view_tickets,
		:analytics_edit_tickets,
		:analytics_manage_tickets,
		:analytics_view_tasks,
		:analytics_edit_tasks,
		:analytics_manage_tasks,
		:view_manage_project_task_reports,
		:analytics_view_onboarding_requests,
		:analytics_edit_onboarding_requests,
		:analytics_manage_onboarding_requests,
		:analytics_view_offboarding_requests,
		:analytics_edit_offboarding_requests,
		:analytics_manage_offboarding_requests,
		:analytics_view_survey_responses,
		:analytics_edit_survey_responses,
		:analytics_manage_survey_responses
	].freeze

	JOURNEY_REQ_SUPERVISOR_REPORT_PRIVILEGES = [
		:analytics_view_journey_requests,
		:analytics_edit_journey_requests,
		:analytics_manage_journey_requests
	].freeze

	PROJECT_MANAGER_REPORT_PRIVILEGES = [].freeze
	PROJECT_MEMBER_REPORT_PRIVILEGES = [].freeze
	PROCUREMENT_MANAGER_REPORT_PRIVILEGES = [
		:analytics_view_contracts,
		:analytics_edit_contracts,
		:analytics_manage_contracts,
		:analytics_view_purchase_orders,
		:analytics_edit_purchase_orders,
		:analytics_manage_purchase_orders
	].freeze
	# V3 project report privileges
	PM_PROJECT_MANAGER_REPORT_PRIVILEGES = [].freeze
	PM_PROJECT_MEMBER_REPORT_PRIVILEGES = [].freeze

	PROBLEM_MANAGER = PROBLEM_MANAGER_REPORT_PRIVILEGES + GENERATE_DOC_GEN_PRIVILEGE + [
		:manage_tickets,
		:export_tickets,
		:edit_ticket_properties,
		:manage_ticket_tasks,
		:view_contacts,
		:export_contacts,
		:view_solutions,
		:view_reports,
		:view_problems,
		:create_problems,
		:edit_problems,
		:delete_problems,
		:view_changes,
		:create_changes,
		:edit_changes,
		:view_ci,
		:manage_ci,
		:export_ci,
		:view_adm_bsm_ag,
		:view_adm_bsm_bs,
		:create_announcements,
		:edit_announcements,
		:view_time_entries,
		:edit_time_entries,
		:view_admin,
		:view_contracts,
		:view_itil_change_custom_reports,
		:view_cmdb_custom_reports,
		:manage_cmdb_custom_reports,
		:delete_cmdb_custom_reports,
		:view_default_ticket_reports,
		:view_ticket_custom_reports,
		:manage_ticket_custom_reports,
		:delete_ticket_custom_reports,
		:edit_note_own,
		:csat_response_view,
		:view_projects,
		:view_manage_project_task_reports,
		:manage_group_members_workload,
		:manage_change_tasks,
		:manage_problem_tasks,
		:reorder_problem_tasks,
		:edit_problem_tasks_dependency,
		:edit_ticket_approval_groups,
    :edit_ticket_approval_chains,
    :edit_change_approval_groups,
    :edit_change_approval_chains,
		:manage_checklist
	]

  FREDDY_MIGRATION_PRIVILEGES = %I(ticket_field_suggester similar_incident_suggester)
  CO_PILOT_ONLY_PRIVILEGES = %I(ai_solution_article_generator ticket_summary_generator ai_writing_assistant resolution_notes_generator reply_suggester freddy_co_pilot freddy_testcase_generator freddy_post_incident_report initiating_change_suggester survey_assist)
  FREDDY_AI_PRIVILEGES = CO_PILOT_ONLY_PRIVILEGES + FREDDY_MIGRATION_PRIVILEGES
	FREDDY_INSIGHTS_PRIVILEGES = %I(ai_freddy_insights)

	EXECUTIVE_INSIGHTS_REPORT_PRIVILEGES = [
		:analytics_view_tickets,
		:analytics_edit_tickets,
		:analytics_manage_tickets,
		:analytics_view_changes,
		:analytics_edit_changes,
		:analytics_manage_changes
	].freeze

	EXECUTIVE_INSIGHTS_PRIVILEGES = [
		:manage_tickets,
		:view_changes
	].freeze

	EXECUTIVE_INSIGHTS = EXECUTIVE_INSIGHTS_PRIVILEGES + FREDDY_INSIGHTS_PRIVILEGES + EXECUTIVE_INSIGHTS_REPORT_PRIVILEGES

  def self.co_pilot_privileges
    Account.current.freddy_migration_enterprise_addon? ? CO_PILOT_ONLY_PRIVILEGES : FREDDY_AI_PRIVILEGES
  end

	CHANGE_MANAGER = CHANGE_MANAGER_REPORT_PRIVILEGES + GENERATE_DOC_GEN_PRIVILEGE + [
		:manage_tickets,
		:export_tickets,
		:edit_ticket_properties,
		:manage_ticket_tasks,
		:view_contacts,
		:export_contacts,
		:view_solutions,
		:view_reports,
		:view_problems,
		:create_problems,
		:edit_problems,
		:view_changes,
		:create_changes,
		:edit_changes,
		:delete_changes,
		:approve_changes,
		:view_releases,
		:create_releases,
		:edit_releases,
		:view_ci,
		:manage_ci,
		:export_ci,
		:view_adm_bsm_ag,
		:view_adm_bsm_bs,
		:create_announcements,
		:edit_announcements,
		:view_time_entries,
		:edit_time_entries,
		:view_admin,
		:view_contracts,
		:view_projects,
		:view_itil_change_custom_reports,
		:manage_itil_change_custom_reports,
		:delete_itil_change_custom_reports,
		:view_cmdb_custom_reports,
		:manage_cmdb_custom_reports,
		:delete_cmdb_custom_reports,
		:view_default_ticket_reports,
		:view_ticket_custom_reports,
		:manage_ticket_custom_reports,
		:delete_ticket_custom_reports,
		:manage_change_templates,
		:edit_note_own,
		:manage_change_lifecycle,
		:csat_response_view,
		:view_manage_project_task_reports,
		:manage_group_members_workload,
		:upsert_status_page_maintenances,
		:delete_status_page_maintenances,
		:manage_problem_tasks,
		:manage_release_tasks,
		:manage_change_tasks,
		:reorder_change_tasks,
		:edit_change_tasks_dependency,
		:upsert_change_status_page_maintenances,
		:delete_change_status_page_maintenances,
		:edit_ticket_approval_groups,
    :edit_ticket_approval_chains,
    :edit_change_approval_groups,
    :manage_checklist,
    :edit_change_approval_chains
	] + CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_SYM

	RELEASE_MANAGER = RELEASE_MANAGER_REPORT_PRIVILEGES + GENERATE_DOC_GEN_PRIVILEGE + [
		:manage_tickets,
		:export_tickets,
		:view_contacts,
		:export_contacts,
		:edit_ticket_properties,
		:manage_ticket_tasks,
		:view_solutions,
		:view_reports,
		:view_changes,
		:create_changes,
		:edit_changes,
		:view_releases,
		:create_releases,
		:edit_releases,
		:delete_releases,
		:view_ci,
		:manage_ci,
		:export_ci,
		:view_adm_bsm_ag,
		:view_adm_bsm_bs,
		:create_announcements,
		:edit_announcements,
		:view_time_entries,
		:edit_time_entries,
		:view_admin,
		:view_contracts,
		:view_itil_change_custom_reports,
		:manage_itil_change_custom_reports,
		:delete_itil_change_custom_reports,
		:view_cmdb_custom_reports,
		:manage_cmdb_custom_reports,
		:delete_cmdb_custom_reports,
		:view_default_ticket_reports,
		:view_ticket_custom_reports,
		:manage_ticket_custom_reports,
		:delete_ticket_custom_reports,
		:edit_note_own,
		:csat_response_view,
		:view_itil_advanced_reports,
		:manage_group_members_workload,
		:manage_change_tasks,
		:manage_release_tasks,
		:reorder_release_tasks,
		:edit_release_tasks_dependency,
		:edit_ticket_approval_groups,
    :edit_ticket_approval_chains,
    :edit_change_approval_groups,
    :edit_change_approval_chains,
		:manage_checklist
	]

	CMDB_ADMIN = CMDB_ADMIN_REPORT_PRIVILEGES + GENERATE_DOC_GEN_PRIVILEGE + [
		:manage_tickets,
		:export_tickets,
		:view_contacts,
		:export_contacts,
		:edit_ticket_properties,
		:manage_ticket_tasks,
		:view_solutions,
		:view_problems,
		:view_changes,
		:view_releases,
		:view_ci,
		:manage_ci,
		:delete_ci,
		:export_ci,
    :view_adm_bsm_ag,
    :create_adm_bsm_ag,
    :edit_adm_bsm_ag,
    :delete_adm_bsm_ag,
    :view_adm_bsm_bs,
    :create_adm_bsm_bs,
    :edit_adm_bsm_bs,
    :delete_adm_bsm_bs,
		:create_announcements,
		:edit_announcements,
		:view_time_entries,
		:manage_configuration_settings,
		:view_admin,
		:manage_cost,
		:view_contracts,
		:manage_contracts,
		:delete_contracts,
		:view_projects,
		:view_cmdb_custom_reports,
		:manage_cmdb_custom_reports,
		:delete_cmdb_custom_reports,
		:view_reports,
		:edit_note_own,
		:csat_response_view,
		:view_manage_project_task_reports,
		:edit_ticket_approval_groups,
    :edit_ticket_approval_chains,
		:manage_checklist
	]

	CONTRACT_MANAGER = CONTRACT_MANAGER_REPORT_PRIVILEGES + GENERATE_DOC_GEN_PRIVILEGE + [
		:manage_tickets,
		:export_tickets,
		:view_contacts,
		:export_contacts,
		:edit_ticket_properties,
		:manage_ticket_tasks,
		:view_solutions,
		:view_problems,
		:view_changes,
		:view_ci,
		:export_ci,
		:view_adm_bsm_ag,
		:view_adm_bsm_bs,
		:create_announcements,
		:edit_announcements,
		:view_time_entries,
		:manage_configuration_settings,
		:view_admin,
		:view_contracts,
		:manage_contracts,
		:delete_contracts,
		:edit_note_own,
		:csat_response_view,
		:edit_ticket_approval_groups,
    :edit_ticket_approval_chains,
		:manage_checklist
	]

	PROJECT_MANAGER = PROJECT_MANAGER_REPORT_PRIVILEGES + GENERATE_DOC_GEN_PRIVILEGE + [
		:manage_tickets,
		:export_tickets,
		:manage_ticket_tasks,
		:view_changes,
		:create_changes,
		:edit_changes,
		:view_ci,
		:export_ci,
		:view_adm_bsm_ag,
		:view_adm_bsm_bs,
		:create_announcements,
		:edit_announcements,
		:view_projects,
		:manage_own_projects,
		:delete_own_projects,
		:edit_note_own,
		:csat_response_view,
		:manage_project_members_workload,
		:manage_change_tasks,
		:analytics_view_services,
    :edit_change_approval_groups,
    :edit_change_approval_chains
	]

	PROJECT_MEMBER = PROJECT_MEMBER_REPORT_PRIVILEGES + GENERATE_DOC_GEN_PRIVILEGE + [
		:manage_tickets,
		:export_tickets,
		:manage_ticket_tasks,
		:view_changes,
		:create_announcements,
		:view_ci,
		:export_ci,
		:view_adm_bsm_ag,
		:view_adm_bsm_bs,
		:view_projects,
		:edit_note_own,
		:csat_response_view
	]

	# V3 project management roles
	FR_PM_PROJECT_MANAGER = GENERATE_DOC_GEN_PRIVILEGE + [
		:view_projects,
		:manage_own_projects,
		:work_on_projects,
		:view_manage_project_task_reports,
		:view_admin,
		:manage_all_projects,
		:manage_tickets,
		:export_tickets,
		:manage_ticket_tasks,
		:view_changes,
		:create_changes,
		:edit_changes,
		:view_ci,
		:view_adm_bsm_ag,
		:view_adm_bsm_bs,
		:export_ci,
		:create_announcements,
		:edit_announcements,
		:edit_note_own,
		:view_problems,
		:create_problems,
		:edit_problems,
		:delete_own_projects, # will be removed after v2 migration
		:csat_response_view,
		:manage_project_members_workload,
		:manage_change_tasks,
		:manage_problem_tasks,
    :edit_change_approval_groups,
    :edit_change_approval_chains
	]

	FR_PM_PROJECT_MEMBER = GENERATE_DOC_GEN_PRIVILEGE + [
		:view_projects,
		:work_on_projects,
		:view_manage_project_task_reports,
		:manage_tickets,
		:export_tickets,
		:manage_ticket_tasks,
		:view_changes,
		:create_announcements,
		:view_ci,
		:export_ci,
		:view_adm_bsm_ag,
		:view_adm_bsm_bs,
		:edit_note_own,
		:view_problems,
		:csat_response_view
	]
	# V3 project management roles ends

	PROCUREMENT_MANAGER = PROCUREMENT_MANAGER_REPORT_PRIVILEGES + GENERATE_DOC_GEN_PRIVILEGE + [
			:manage_tickets,
			:export_tickets,
			:edit_ticket_properties,
			:manage_ticket_tasks,
			:edit_note,
			:view_ci,
			:manage_ci,
			:export_ci,
			:manage_cost,
			:view_adm_bsm_ag,
			:view_adm_bsm_bs,
			:view_contracts,
			:manage_contracts,
			:manage_configuration_settings,
			:view_admin,
			:create_and_edit_purchase_orders,
			:view_purchase_orders,
			:delete_purchase_orders,
			:csat_response_view,
			:edit_ticket_approval_groups,
	    :edit_ticket_approval_chains
  ]

	IT_AGENT = GENERATE_DOC_GEN_PRIVILEGE + [
			:manage_tickets,
			:export_tickets,
			:reply_ticket,
			:forward_ticket,
			:merge_or_split_ticket,
			:edit_ticket_properties,
			:manage_ticket_tasks,
			:edit_conversation,
			:delete_meeting,
			:view_time_entries,
			:edit_time_entries,
			:edit_note,
			:delete_ticket,
			:notify_oncall_responders,
			:csat_response_view,
			:view_forums,
			:manage_forums,
			:create_topic,
			:delete_topic,
			:edit_topic,
			:view_problems,
			:create_problems,
			:edit_problems,
			:delete_problems,
			:view_changes,
			:create_changes,
			:edit_changes,
			:delete_changes,
			:view_releases,
			:create_releases,
			:edit_releases,
			:delete_releases,
			:view_ci,
			:manage_ci,
			:delete_ci,
			:export_ci,
			:manage_cost,
			:view_adm_bsm_ag,
			:view_adm_bsm_bs,
			:view_contracts,
			:manage_contracts,
			:delete_contracts,
			:create_and_edit_purchase_orders,
			:view_purchase_orders,
			:delete_purchase_orders,
			:view_projects,
			:work_on_projects,
			:manage_own_projects,
			:create_announcements,
			:edit_announcements,
			:delete_announcements,
			:view_solutions,
			:delete_solution,
			:publish_solution,
			:view_alerts,
			:manage_alerts,
			:solution_article_generator,
			:manage_change_tasks,
			:manage_problem_tasks,
			:manage_release_tasks,
			:edit_ticket_approval_groups,
	    :edit_ticket_approval_chains,
		  :edit_change_approval_groups,
      :manage_checklist,
		  :edit_change_approval_chains
	] + CHANGE_RISK_SURVEY_IT_AGENT_PRIVILEGES_SYM

	IT_SUPERVISOR_REPORT_PRIVILEGES = [
		:view_itil_advanced_reports,
		:analytics_view_tickets,
		:analytics_edit_tickets,
		:analytics_manage_tickets,
		:analytics_view_problems,
		:analytics_edit_problems,
		:analytics_manage_problems,
		:analytics_view_changes,
		:analytics_edit_changes,
		:analytics_manage_changes,
		:analytics_view_releases,
		:analytics_edit_releases,
		:analytics_manage_releases,
		:analytics_view_assets,
		:analytics_edit_assets,
		:analytics_manage_assets,
		:analytics_view_tasks,
		:analytics_edit_tasks,
		:analytics_manage_tasks,
		:analytics_view_timesheets,
		:analytics_edit_timesheets,
		:analytics_manage_timesheets,
		:analytics_view_alerts,
		:analytics_edit_alerts,
		:analytics_manage_alerts,
		:analytics_view_contracts,
		:analytics_edit_contracts,
		:analytics_manage_contracts,
		:analytics_view_purchase_orders,
		:analytics_edit_purchase_orders,
		:analytics_manage_purchase_orders,
		:analytics_view_software,
		:analytics_edit_software,
		:analytics_manage_software,
		:view_manage_project_task_reports,
		:analytics_view_onboarding_requests,
		:analytics_edit_onboarding_requests,
		:analytics_manage_onboarding_requests,
		:analytics_view_offboarding_requests,
		:analytics_edit_offboarding_requests,
		:analytics_manage_offboarding_requests,
		:analytics_view_services,
		:analytics_edit_services,
		:analytics_manage_services,
		:analytics_view_survey_responses,
		:analytics_edit_survey_responses,
		:analytics_manage_survey_responses
	].freeze

	BUSINESS_TEAM_SUPERVISOR_ONBOARDING_PRIVILEGES = [
		:view_all_onboarding_requests
	]

	BUSINESS_TEAM_SUPERVISOR_OFFBOARDING_PRIVILEGES = [
		:view_all_offboarding_requests
	]

	IT_SUPERVISOR = if BaseRedis.key_exists?(Redis::RedisKeys::INSIGHTS_ROLE_FRICTION)
		IT_AGENT + FREDDY_INSIGHTS_PRIVILEGES + IT_SUPERVISOR_REPORT_PRIVILEGES +
		[
			:view_manage_knowledge_cues,
			:manage_group_members_workload,
			:manage_project_members_workload,
			:manage_status_page_incidents,
			:delete_status_page_incidents,
			:mi_create,
			:mi_promote,
			:mi_demote,
			:create_post_incident_report,
			:manage_post_incident_report,
			:reorder_ticket_tasks,
			:edit_ticket_tasks_dependency,
			:reorder_change_tasks,
			:edit_change_tasks_dependency,
			:reorder_problem_tasks,
			:edit_problem_tasks_dependency,
			:reorder_release_tasks,
			:edit_release_tasks_dependency,
			:cancel_ticket_approvals,
			:cancel_change_approvals,
			:upsert_change_status_page_maintenances,
			:delete_change_status_page_maintenances,
			:delete_meeting,
			:review_post_incident_report,
			:manage_checklist,
    	:create_adm_bsm_ag,
    	:edit_adm_bsm_ag,
    	:delete_adm_bsm_ag,
    	:create_adm_bsm_bs,
    	:edit_adm_bsm_bs,
    	:delete_adm_bsm_bs,
		:publish_article_template,
		:delete_article_template
		] + CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_SYM
	else
		IT_AGENT + IT_SUPERVISOR_REPORT_PRIVILEGES +
		[
			:view_manage_knowledge_cues,
			:manage_group_members_workload,
			:manage_project_members_workload,
			:manage_status_page_incidents,
			:delete_status_page_incidents,
			:mi_create,
			:mi_promote,
			:mi_demote,
			:create_post_incident_report,
			:manage_post_incident_report,
			:reorder_ticket_tasks,
			:edit_ticket_tasks_dependency,
			:reorder_change_tasks,
			:edit_change_tasks_dependency,
			:reorder_problem_tasks,
			:edit_problem_tasks_dependency,
			:reorder_release_tasks,
			:edit_release_tasks_dependency,
			:cancel_ticket_approvals,
			:cancel_change_approvals,
			:upsert_change_status_page_maintenances,
			:delete_change_status_page_maintenances,
			:delete_meeting,
			:review_post_incident_report,
			:manage_checklist,
    	:create_adm_bsm_ag,
    	:edit_adm_bsm_ag,
    	:delete_adm_bsm_ag,
    	:create_adm_bsm_bs,
    	:edit_adm_bsm_bs,
    	:delete_adm_bsm_bs,
		:publish_article_template,
		:delete_article_template
		] + CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_SYM
	end

	WORKSPACE_ADMIN_REPORT_PRIVILEGES = [
		:analytics_view_users,
		:analytics_edit_users,
		:analytics_manage_users,
		:analytics_view_groups,
		:analytics_edit_groups,
		:analytics_manage_groups,
		:analytics_view_departments,
		:analytics_edit_departments,
		:analytics_manage_departments,
		:analytics_view_orchestration,
		:analytics_edit_orchestration,
		:analytics_manage_orchestration,
		:analytics_view_virtual_agent,
		:analytics_edit_virtual_agent,
		:analytics_manage_virtual_agent,
		:analytics_view_oncall,
		:analytics_edit_oncall,
		:analytics_manage_oncall,
		:analytics_view_services,
		:analytics_edit_services,
		:analytics_manage_services,
		:analytics_view_time_off,
		:analytics_edit_time_off,
		:analytics_manage_time_off
	].freeze

	WORKSPACE_ADMIN_PRIVILEGES = WORKSPACE_ADMIN_REPORT_PRIVILEGES + CHECKLIST_TEMPLATE_PRIVILEGES + [
		:view_admin,
		:manage_workspace,
		:view_agents,
		:manage_agents,
		:delete_agent,
		:view_roles,
		:export_agents,
		:assume_agent_identity,
		:manage_agent_skills,
		:manage_agent_load,
		:manage_agent_workschedule,
		:request_for_absence_for_someone_else,
		:manage_canned_responses,
		:manage_dispatch_rules,
		:manage_alert_workflows,
		:manage_supervisor_rules,
		:manage_scenario_automation_rules,
		:manage_email_settings,
		:manage_ticket_templates,
		:manage_change_templates,
		:manage_pir_templates,
		:delete_meeting,
		:view_department,
		:edit_service_catalog,
		:delete_service_catalog,
		:delete_service_item_fields,
		:manage_change_lifecycle,
		:manage_closure_rules,
		:schedule_tickets,
		:view_schedules,
		:manage_schedules,
		:override_shifts,
		:manage_agent_availability,
		:manage_fields_and_tags,
		:manage_business_calendars_and_sla_policies,
		:manage_customer_satisfaction_surveys,
		:view_surveys,
		:create_surveys,
		:edit_surveys,
		:delete_surveys,
		:view_triggers,
		:create_triggers,
		:edit_triggers,
		:delete_triggers,
		:configure_gamification,
		:manage_sandbox,
		:manage_credentials,
		:manage_audit_logs,
		:configure_alert_management,
		:view_contacts,
		:export_contacts,
		:manage_solutions,
		:manage_status_page_configs,
		:upsert_status_page_maintenances,
		:delete_status_page_maintenances,
		:manage_team_dashboards,
		:create_shared_fields,
		:edit_shared_fields,
		:delete_shared_fields,
		:view_workspace,
		:view_assignment_policies,
    :create_assignment_policies,
    :edit_assignment_policies,
    :delete_assignment_policies,
		*CHANGE_RISK_ADMIN_PRIVILEGES
	].freeze

	JOURNEY_ADMIN_PRIVILEGES = [
		:view_admin,
		:manage_audit_logs,
		:view_contacts,
		:manage_email_settings,
		:view_department,
		:view_journeys,
		:create_journeys,
		:edit_journeys,
		:delete_journeys
	]

	# Ensure that the order is preserved, this is referenced by index in lib/journeys/api_helper.rb.
	JOURNEY_REQ_OWNER_PRIVILEGES = [
		:view_journey_requests,
		:edit_journey_requests,
		:cancel_journey_requests,
		:delete_journey_requests
	]

	JOURNEY_REQ_SUPERVISOR_PRIVILEGES = [
		:view_journey_requests,
		:edit_journey_requests,
		:cancel_journey_requests,
		:delete_journey_requests,
		:view_itil_advanced_reports
	]

SCOPE_HASH = {
  tickets: [{
      scope: :all_tickets,
      text: 'agent.global',
      info_text: 'agent.global_info'
   },
   {  scope: :group_tickets,
      text: 'agent.group',
      info_text: 'agent.group_info'
   },
   {  scope: :spec_group_tickets,
      text: 'agent.spec_group',
      info_text: 'agent.spec_group_info'
   },
   {  scope: :assigned_tickets,
      text: 'agent.individual',
      info_text: 'agent.individual_info'
  }],
  problems: [{
      scope: :all_problems,
      text: 'agent.global',
      info_text: 'agent.global_info'
   },
   {  scope: :group_problems,
      text: 'agent.group',
      info_text: 'agent.group_info'
   },
   {  scope: :spec_group_problems,
      text: 'agent.spec_group',
      info_text: 'agent.spec_group_info'
   },
   {  scope: :assigned_problems,
      text: 'agent.individual',
      info_text: 'agent.individual_info'
  }],
  changes: [{
      scope: :all_changes,
      text: 'agent.global',
      info_text: 'agent.global_info'
   },
   {  scope: :group_changes,
      text: 'agent.group',
      info_text: 'agent.group_info'
   },
   {  scope: :spec_group_changes,
      text: 'agent.spec_group',
      info_text: 'agent.spec_group_info'
   },
   {  scope: :assigned_changes,
      text: 'agent.individual',
      info_text: 'agent.individual_info'
  }],
  releases: [{
      scope: :all_releases,
      text: 'agent.global',
      info_text: 'agent.global_info'
   },
   {  scope: :group_releases,
      text: 'agent.group',
      info_text: 'agent.group_info'
   },
   {  scope: :spec_group_releases,
      text: 'agent.spec_group',
      info_text: 'agent.spec_group_info'
   },
   {  scope: :assigned_releases,
      text: 'agent.individual',
      info_text: 'agent.individual_info'
  }],
  assets: [{
      scope: :all_assets,
      text: 'agent.global',
      info_text: 'agent.global_info_assets'
   },
   {  scope: :group_assets,
      text: 'agent.group',
      info_text: 'agent.group_info_assets'
   },
   {  scope: :spec_group_assets,
      text: 'agent.spec_group',
      info_text: 'agent.spec_group_info'
   },
   {  scope: :assigned_assets,
      text: 'agent.individual',
      info_text: 'agent.individual_info'
   }],
  solutions: [{
      scope: :all_solutions,
      text: 'agent.global',
      info_text: 'agent.solution_global_info'
   },
   {  scope: :group_solutions,
      text: 'agent.group',
      info_text: 'agent.solution_group_info'
   },
   {  scope: :spec_group_solutions,
      text: 'agent.spec_group',
      info_text: 'agent.spec_group_info'
   },
  {  scope: :assigned_solutions,
      text: 'agent.individual',
      info_text: 'agent.solution_individual_info'
  }],
  contracts: [{
  	scope: :all_contracts,
  	text: 'agent.global',
  	info_text: 'agent.global_info_contracts'
  },
  {
  	scope: :group_contracts,
  	text: 'agent.group',
  	info_text: 'agent.group_info_contracts'
  },
  {  scope: :spec_group_contracts,
      text: 'agent.spec_group',
      info_text: 'agent.spec_group_info'
  },
  {  scope: :assigned_contracts,
      text: 'agent.individual',
      info_text: 'agent.individual_info'
  }],
}

	# Define the mapping of existing privileges to the split up new privileges with feature flags

	# Eg: PRIVILEGE_SPLIT_UP_MAPPING = { manage_users: { new_privileges: [:manage_workspace, :manage_agents].freeze,
	# 										flag: :esm_ws_privileges_splitup }.freeze
	# 	}.freeze
  	PRIVILEGE_SPLIT_UP_MAPPING = {
		generate_view_docs: { new_privileges: [:view_requested_document, :generate_requested_document],
							flag: :esm_doc_list_view },
		generate_view_restricted_docs: { new_privileges: [:view_requested_document_restricted, :generate_requested_document_restricted],
										flag: :esm_doc_list_view },
		edit_service_catalog: { new_privileges: [:view_checklist_template, :create_checklist_template, :edit_checklist_template, :delete_checklist_template, :manage_checklist_template_mappings],
										flag: :esm_agent_checklist },
		edit_ticket_properties: { new_privileges: [:manage_checklist],
										flag: :esm_agent_checklist }
  	}.deep_freeze

	# Generate the SPLITTED_PRIVILEGES_MAPPING of new privileges to existing privileges with feature flags
	SPLITTED_PRIVILEGES_MAPPING = PRIVILEGE_SPLIT_UP_MAPPING.each_with_object({}) do |(old_privilege, details), splitted_mapping|
		details[:new_privileges].each do |new_privilege|
			splitted_mapping[new_privilege] = { old_privilege: old_privilege, flag: details[:flag] }.freeze
		end
	end.freeze

	PRIVILEGE_MIGRATION_MAP = {
		'edit_ticket_properties' => ['move_tickets'],
		'edit_changes' => ['move_changes'],
		'edit_problems' => ['move_problems'],
		'edit_releases' => ['move_releases'],
	}.freeze

	PRIVILEGES_TO_REMOVE = [:move_tickets, :move_problems, :move_changes, :move_releases].freeze

	RESTRICTED_FS_AGENT_PRIVILEGES = [:export_contacts, :export_agents, :export_tickets, :export_ci, :manage_agents, :delete_agent, :assume_agent_identity, :manage_account].freeze

	# Dummy privileges that are reserved for future use or are currently not in use.
	# Additionally, these privileges have not been onboarded into the FreshID platform.
	DUMMY_PRIVILEGES = %w(privilege_5 privilege_6 privilege_7 privilege_8 privilege_9 privilege_10 privilege_11 privilege_12).map(&:to_sym).freeze

	IRP_PRIVILEGES = {
    itsm_agent_availability: %w[
      request_for_absence_for_someone_else manage_agent_workschedule analytics_view_time_off analytics_edit_time_off analytics_manage_time_off
    ],
		route_iq: %w[
      manage_agent_load view_assignment_policies create_assignment_policies edit_assignment_policies delete_assignment_policies
    ],
    itsm_irp_agent_skills: %w[
      manage_agent_skills
    ]
  }.freeze

  # Agent (change module) privileges for change risk survey (string form for API/scripts)
  CHANGE_RISK_SURVEY_AGENT_PRIVILEGES = CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_SYM.map(&:to_s).freeze

  # Default agent role names that get change risk survey agent privileges enabled by default (migration + new account)
  ROLES_WITH_CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_BY_DEFAULT = [IT_SUPERVISOR_ROLE_NAME, CHANGE_MANAGER_ROLE_NAME, IT_AGENT_ROLE_NAME].freeze
end
