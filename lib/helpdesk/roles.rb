module Helpdesk
  module Roles

    include Itil::RolesConstants

    #This constant is defined to differentiate view_contact privilege and other admin privileges
    ADMIN_PRIVILEGES = [
      :manage_workspace,
      :view_agents,
      :manage_agents,
      :delete_agent,
      :view_roles,
      :manage_roles,
      :assume_agent_identity,
      :manage_canned_responses,
      :manage_dispatch_rules,
      :manage_alert_workflows,
      :manage_supervisor_rules,
      :manage_scenario_automation_rules,
      :manage_email_settings,
      :admin_tasks,
      :manage_account
    ]
    # This constant is used to list all privilege that can be given in a admin role
    # When creating a new admin role, the new role must have privilege present in this constant
    # Update any new admin privilege here as well
    ESM_ADMIN_PRIVILEGES = (%w(
      view_admin
      manage_workspace
      view_agents
      manage_agents
      delete_agent
      view_roles
      manage_roles
      export_agents
      assume_agent_identity
      manage_agent_skills
      manage_agent_load
      manage_agent_workschedule
      request_for_absence_for_someone_else
      manage_canned_responses
      manage_dispatch_rules
      manage_alert_workflows
      manage_supervisor_rules
      manage_scenario_automation_rules
      manage_email_settings
      manage_ticket_templates
      manage_change_templates
      manage_pir_templates
      manage_configuration_settings
      manage_department
      view_department
      delete_department
      edit_service_catalog
      delete_service_item_fields
      delete_service_catalog
      manage_change_lifecycle
      manage_closure_rules
      schedule_tickets
      view_schedules
      manage_schedules
      override_shifts
      manage_agent_availability
      manage_all_projects
      manage_fields_and_tags
      manage_restricted_field_group_placeholders
      manage_business_calendars_and_sla_policies
      manage_customer_satisfaction_surveys
      configure_gamification
      manage_sandbox
      manage_credentials
      manage_audit_logs
      configure_alert_management
      configure_service_health
      configure_financial_management
      view_contacts
      export_contacts
      manage_contacts
      assume_contact_identity
      delete_contact
      admin_tasks
      manage_account
      manage_solutions
      manage_status_page_configs
      upsert_status_page_maintenances
      delete_status_page_maintenances
      analytics_view_users
      analytics_edit_users
      analytics_manage_users
      analytics_view_groups
      analytics_edit_groups
      analytics_manage_groups
      analytics_view_departments
      analytics_edit_departments
      analytics_manage_departments
      analytics_view_orchestration
      analytics_edit_orchestration
      analytics_manage_orchestration
      analytics_view_virtual_agent
      analytics_edit_virtual_agent
      analytics_manage_virtual_agent
      analytics_view_oncall
      analytics_edit_oncall
      analytics_manage_oncall
      freddy_insights
      analytics_view_kbase
      analytics_edit_kbase
      analytics_manage_kbase
      manage_team_dashboards
      analytics_view_freddy_ai_agent
      analytics_edit_freddy_ai_agent
      analytics_manage_freddy_ai_agent
      view_surveys
      create_surveys
      edit_surveys
      delete_surveys
      view_triggers
      create_triggers
      edit_triggers
      delete_triggers
      analytics_view_copilot
      analytics_edit_copilot
      analytics_manage_copilot
      create_shared_fields
      edit_shared_fields
      delete_shared_fields
      view_workspace
      view_locations
      manage_locations
      analytics_view_workspace
      analytics_edit_workspace
      analytics_manage_workspace
      view_journeys
      create_journeys
      edit_journeys
      delete_journeys
      view_assignment_policies
      create_assignment_policies
      edit_assignment_policies
      delete_assignment_policies
      analytics_view_time_off
      analytics_edit_time_off
      analytics_manage_time_off
      view_checklist_template
      create_checklist_template
      edit_checklist_template
      delete_checklist_template
      manage_checklist_template_mappings
    ) + Itil::RolesConstants::CHANGE_RISK_ADMIN_PRIVILEGES.map(&:to_s)).freeze

    ACCOUNT_ADMINISTRATOR = ACCOUNT_ADMIN_REPORT_PRIVILEGES + CHECKLIST_TEMPLATE_PRIVILEGES + [
      :manage_tickets,
      :export_tickets,
      :reply_ticket,
      :forward_ticket,
      :merge_or_split_ticket,
      :edit_ticket_properties,
      :cancel_ticket_approvals,
      :cancel_change_approvals,
      :manage_ticket_tasks,
      :edit_conversation,
      :delete_meeting,
      :edit_note,
      :view_time_entries,
      :edit_time_entries,
      :delete_ticket,
      :view_solutions,
      :publish_solution,
      :delete_solution,
      :manage_solutions,
      :view_forums,
      :manage_forums,
      :create_topic,
      :edit_topic,
      :delete_topic,
      :view_contacts,
      :manage_contacts,
      :assume_contact_identity,
      :delete_contact,
      :view_reports,
      :view_admin,
      :manage_workspace,
      :view_agents,
      :manage_agents,
      :delete_agent,
      :view_roles,
      :manage_roles,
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
      :admin_tasks,
      :manage_account,
      :view_problems,
      :create_problems,
      :edit_problems,
      :delete_problems,
      :view_changes,
      :create_changes,
      :edit_changes,
      :delete_changes,
      :approve_changes,
      :view_releases,
      :create_releases,
      :edit_releases,
      :delete_releases,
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
      :delete_announcements,
      :manage_configuration_settings,
      :manage_cost,
      :view_contracts,
      :manage_contracts,
      :delete_contracts,
      :view_projects,
      :manage_all_projects,
      :delete_all_projects,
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
      :view_itil_advanced_reports,
      :manage_department,
      :view_department,
      :delete_department,
      :manage_ticket_templates,
      :manage_change_templates,
      :manage_pir_templates,
      :edit_service_catalog,
      :delete_service_catalog,
      :delete_service_item_fields,
      :manage_change_lifecycle,
      :schedule_tickets,
      :manage_agent_availability,
      :manage_closure_rules,
      :view_alerts,
      :manage_alerts,
      :privilege_5,
      :privilege_6,
      :privilege_7,
      :privilege_8,
      :privilege_9,
      :privilege_10,
      :create_and_edit_purchase_orders,
      :view_purchase_orders,
      :delete_purchase_orders,
      :privilege_11,
      :privilege_12,
      :csat_response_view,
      :work_on_projects,
      :manage_own_projects,
      :view_manage_project_task_reports,
      :view_manage_knowledge_cues,
      :freddy_insights,
      :solution_article_generator,
      :view_schedules,
      :manage_schedules,
      :override_shifts,
      :manage_group_members_workload,
      :manage_project_members_workload,
      :notify_oncall_responders,
      :manage_fields_and_tags,
      :manage_business_calendars_and_sla_policies,
      :manage_customer_satisfaction_surveys,
      :configure_gamification,
      :manage_sandbox,
      :manage_credentials,
      :configure_alert_management,
      :manage_audit_logs,
      :configure_financial_management,
      :mi_create,
      :mi_promote,
      :mi_demote,
      :manage_status_page_configs,
      :manage_status_page_incidents,
      :delete_status_page_incidents,
      :upsert_status_page_maintenances,
      :delete_status_page_maintenances,
      :create_post_incident_report,
      :manage_post_incident_report,
      :reorder_ticket_tasks,
      :edit_ticket_tasks_dependency,
      :manage_change_tasks,
      :reorder_change_tasks,
      :edit_change_tasks_dependency,
      :manage_problem_tasks,
      :reorder_problem_tasks,
      :edit_problem_tasks_dependency,
      :manage_release_tasks,
      :reorder_release_tasks,
      :edit_release_tasks_dependency,
      :generate_view_docs,
      :edit_ticket_approval_groups,
      :edit_ticket_approval_chains,
      :edit_change_approval_groups,
      :edit_change_approval_chains,
      :create_shared_fields,
      :edit_shared_fields,
      :delete_shared_fields,
      :view_assignment_policies,
      :create_assignment_policies,
      :edit_assignment_policies,
      :delete_assignment_policies,
      :manage_checklist,
      *Itil::RolesConstants::CHANGE_RISK_ADMIN_PRIVILEGES
    ]

    ESM_ADMIN_PRIVILEGES_AS_SYM = ESM_ADMIN_PRIVILEGES.map(&:to_sym)

    ADMINISTRATOR = ADMINISTRATOR_REPORT_PRIVILEGES + CHECKLIST_TEMPLATE_PRIVILEGES + [
      :manage_tickets,
      :export_tickets,
      :reply_ticket,
      :forward_ticket,
      :merge_or_split_ticket,
      :edit_ticket_properties,
      :cancel_ticket_approvals,
      :cancel_change_approvals,
      :manage_ticket_tasks,
      :edit_conversation,
      :delete_meeting,
      :edit_note,
      :view_time_entries,
      :edit_time_entries,
      :delete_ticket,
      :view_solutions,
      :publish_solution,
      :delete_solution,
      :manage_solutions,
      :view_forums,
      :manage_forums,
      :create_topic,
      :edit_topic,
      :delete_topic,
      :view_contacts,
      :manage_contacts,
      :assume_contact_identity,
      :delete_contact,
      :view_reports,
      :view_admin,
      :manage_workspace,
      :view_agents,
      :manage_agents,
      :delete_agent,
      :view_roles,
      :manage_roles,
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
      :admin_tasks,
      :view_problems,
      :create_problems,
      :edit_problems,
      :delete_problems,
      :view_changes,
      :create_changes,
      :edit_changes,
      :delete_changes,
      :approve_changes,
      :view_releases,
      :create_releases,
      :edit_releases,
      :delete_releases,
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
      :delete_announcements,
      :manage_configuration_settings,
      :manage_cost,
      :view_contracts,
      :manage_contracts,
      :delete_contracts,
      :view_projects,
      :manage_all_projects,
      :delete_all_projects,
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
      :view_itil_advanced_reports,
      :manage_department,
      :view_department,
      :delete_department,
      :manage_ticket_templates,
      :manage_change_templates,
      :manage_pir_templates,
      :edit_service_catalog,
      :delete_service_catalog,
      :delete_service_item_fields,
      :manage_agent_availability,
      :manage_closure_rules,
      :view_alerts,
      :manage_alerts,
      :privilege_5,
      :privilege_6,
      :privilege_7,
      :privilege_8,
      :privilege_9,
      :privilege_10,
      :manage_change_lifecycle,
      :schedule_tickets,
      :create_and_edit_purchase_orders,
      :view_purchase_orders,
      :delete_purchase_orders,
      :privilege_11,
      :privilege_12,
      :csat_response_view,
      :work_on_projects,
      :view_manage_project_task_reports,
      :manage_own_projects,
      :view_manage_knowledge_cues,
      :freddy_insights,
      :solution_article_generator,
      :view_schedules,
      :manage_schedules,
      :override_shifts,
      :manage_group_members_workload,
      :manage_project_members_workload,
      :notify_oncall_responders,
      :manage_fields_and_tags,
      :manage_business_calendars_and_sla_policies,
      :manage_customer_satisfaction_surveys,
      :configure_gamification,
      :manage_sandbox,
      :manage_credentials,
      :configure_alert_management,
      :manage_audit_logs,
      :configure_financial_management,
      :mi_create,
      :mi_promote,
      :mi_demote,
      :manage_status_page_configs,
      :manage_status_page_incidents,
      :delete_status_page_incidents,
      :upsert_status_page_maintenances,
      :delete_status_page_maintenances,
      :create_post_incident_report,
      :manage_post_incident_report,
      :reorder_ticket_tasks,
      :edit_ticket_tasks_dependency,
      :manage_change_tasks,
      :reorder_change_tasks,
      :edit_change_tasks_dependency,
      :manage_problem_tasks,
      :reorder_problem_tasks,
      :edit_problem_tasks_dependency,
      :manage_release_tasks,
      :reorder_release_tasks,
      :edit_release_tasks_dependency,
      :generate_view_docs,
      :edit_ticket_approval_groups,
      :edit_ticket_approval_chains,
      :edit_change_approval_groups,
      :edit_change_approval_chains,
      :create_shared_fields,
      :edit_shared_fields,
      :delete_shared_fields,
      :view_assignment_policies,
      :create_assignment_policies,
      :edit_assignment_policies,
      :delete_assignment_policies,
      :manage_checklist,
      *Itil::RolesConstants::CHANGE_RISK_ADMIN_PRIVILEGES
    ]

    SUPERVISOR = SUPERVISOR_REPORT_PRIVILEGES + [
      :manage_tickets,
      :export_tickets,
      :reply_ticket,
      :forward_ticket,
      :merge_or_split_ticket,
      :edit_ticket_properties,
      :manage_ticket_tasks,
      :edit_conversation,
      :delete_meeting,
      :edit_note,
      :view_time_entries,
      :edit_time_entries,
      :delete_ticket,
      :view_solutions,
      :publish_solution,
      :delete_solution,
      :manage_solutions,
      :view_forums,
      :manage_forums,
      :create_topic,
      :edit_topic,
      :delete_topic,
      :view_contacts,
      :manage_contacts,
      :delete_contact,
      :view_reports,
      :view_problems,
      :create_problems,
      :edit_problems,
      :view_ci,
      :manage_ci,
      :export_ci,
      :view_admin,
      :view_contracts,
      :view_projects,
      :view_cmdb_custom_reports,
      :manage_cmdb_custom_reports,
      :delete_cmdb_custom_reports,
      :view_default_ticket_reports,
      :view_ticket_custom_reports,
      :manage_ticket_custom_reports,
      :delete_ticket_custom_reports,
      :view_itil_advanced_reports,
      :privilege_5,
      :privilege_6,
      :privilege_7,
      :privilege_8,
      :privilege_9,
      :privilege_10,
      :csat_response_view,
      :view_manage_project_task_reports,
      :solution_article_generator,
      :view_manage_knowledge_cues,
      :manage_group_members_workload,
      :notify_oncall_responders,
      :manage_status_page_incidents,
      :delete_status_page_incidents,
      :mi_create,
      :mi_promote,
      :mi_demote,
      :create_post_incident_report,
      :manage_post_incident_report,
      :manage_problem_tasks,
      :generate_view_docs,
      :edit_ticket_approval_groups,
      :edit_ticket_approval_chains,
      :manage_checklist
    ]

    AGENT = AGENT_REPORT_PRIVILEGES + [
      :manage_tickets,
      :export_tickets,
      :reply_ticket,
      :forward_ticket,
      :merge_or_split_ticket,
      :edit_ticket_properties,
      :manage_ticket_tasks,
      :edit_conversation,
      :delete_meeting,
      :edit_note,
      :view_time_entries,
      :edit_time_entries,
      :delete_ticket,
      :view_solutions,
      :publish_solution,
      :delete_solution,
      :manage_solutions,
      :solution_article_generator,
      :view_forums,
      :create_topic,
      :edit_topic,
      :delete_topic,
      :view_contacts,
      :manage_contacts,
      :delete_contact,
      :view_problems,
      :create_problems,
      :edit_problems,
      :view_changes,
      :create_changes,
      :edit_changes,
      :view_ci,
      :manage_ci,
      :export_ci,
      :view_adm_bsm_ag,
      :edit_adm_bsm_ag,
      :view_adm_bsm_bs,
      :edit_adm_bsm_bs,
      :create_announcements,
      :edit_announcements,
      :view_admin,
      :view_contracts,
      :view_projects,
      :privilege_5,
      :privilege_6,
      :privilege_7,
      :csat_response_view,
      :view_manage_project_task_reports,
      :notify_oncall_responders,
      :manage_change_tasks,
      :manage_problem_tasks,
      :generate_view_docs,
      :edit_ticket_approval_groups,
      :edit_ticket_approval_chains,
      :edit_change_approval_groups,
      :edit_change_approval_chains,
      :manage_checklist
    ]

    RESTRICTED_AGENT = [
      :manage_tickets,
      :export_tickets,
      :reply_ticket,
      :forward_ticket,
      :merge_or_split_ticket,
      :edit_ticket_properties,
      :edit_conversation,
      :edit_note,
      :view_time_entries,
      :edit_time_entries,
      :delete_ticket,
      :view_solutions,
      :publish_solution,
      :delete_solution,
      :manage_solutions,
      :view_forums,
      :create_topic,
      :edit_topic,
      :delete_topic,
      :view_problems,
      :create_problems,
      :edit_problems,
      :view_ci,
      :export_ci,
      :view_contracts,
      :csat_response_view,
      :generate_view_docs,
      :edit_ticket_approval_groups,
      :edit_ticket_approval_chains,
      :manage_checklist
    ]
    IT_OPS_AGENT = (AGENT - DUMMY_PRIVILEGES) + IT_OPS_AGENT_REPORT_PRIVILEGES + [
      :view_alerts,
      :manage_alerts,
      :view_schedules,
      :manage_schedules,
      :override_shifts,
      :notify_oncall_responders,
      :configure_alert_management,
      :mi_create,
      :mi_promote,
      :mi_demote,
      :manage_status_page_incidents,
      :delete_status_page_incidents,
      :manage_change_lifecycle,
      :upsert_status_page_maintenances,
      :delete_status_page_maintenances,
      :create_post_incident_report,
      :manage_post_incident_report,
      :upsert_change_status_page_maintenances,
      :delete_change_status_page_maintenances
    ]

    BUSINESS_TEAM_AGENT = [
      :manage_tickets,
      :export_tickets,
      :reply_ticket,
      :forward_ticket,
      :edit_note,
      :edit_conversation,
      :merge_or_split_ticket,
      :edit_ticket_properties,
      :move_tickets,
      :manage_ticket_tasks,
      :view_time_entries,
      :edit_time_entries,
      :csat_response_view,
      :delete_ticket,
      :view_solutions,
      :publish_solution,
      :delete_solution,
      :view_projects,
      :work_on_projects,
      :manage_own_projects,
      :create_announcements,
      :edit_announcements,
      :delete_announcements,
      :notify_oncall_responders,
      :generate_view_docs,
      :edit_ticket_approval_groups,
      :edit_ticket_approval_chains,
      :manage_checklist
    ]

    UNACCESSIBLE_BUSINESS_WORKSPACE_PRIVILEGES = [
      :manage_change_lifecycle,
      :view_problems,
      :view_changes,
      :view_releases,
      :manage_problems,
      :create_problems,
      :edit_problems,
      :move_problems,
      :manage_changes,
      :create_changes,
      :edit_changes,
      :move_changes,
      :manage_itil_change_custom_reports,
      :configure_alert_management,
      :view_alerts,
      :manage_alerts,
      :delete_problems,
      :manage_releases,
      :edit_releases,
      :move_releases,
      :create_releases,
      :delete_changes,
      :delete_releases,
      :notify_oncall_responders,
      :manage_change_templates,
      :view_itil_change_custom_reports,
      :delete_itil_change_custom_reports,
      :manage_status_page_incidents,
      :delete_status_page_incidents,
      :manage_status_page_configs,
      :upsert_status_page_maintenances,
      :delete_status_page_maintenances,
      :mi_create,
      :mi_promote,
      :mi_demote,
      :create_post_incident_report,
      :manage_post_incident_report,
      :manage_change_tasks,
      :reorder_change_tasks,
      :edit_change_tasks_dependency,
      :manage_problem_tasks,
      :reorder_problem_tasks,
      :edit_problem_tasks_dependency,
      :manage_release_tasks,
      :reorder_release_tasks,
      :edit_release_tasks_dependency,
      :edit_change_approval_groups,
      :edit_change_approval_chains
    ]

    UNACCESSIBLE_IT_WS_PRIVS_FOR_BUSINESS_AGENT = [
      :reply_ticket,
      :forward_ticket,
      :edit_note,
      :edit_conversation,
      :merge_or_split_ticket,
      :edit_ticket_properties,
      :manage_ticket_tasks,
      :view_time_entries,
      :edit_time_entries,
      :csat_response_view,
      :delete_ticket,
      :notify_oncall_responders,
      :edit_ticket_approval_groups,
      :edit_ticket_approval_chains,
      :move_tickets
    ]

    UNACCESSIBLE_IT_WS_PRIVS_FOR_BUSINESS_AGENT_NEW = [
      :publish_solution,
      :delete_solution,
      :manage_solutions,
      :create_announcements,
      :edit_announcements,
      :delete_announcements
    ]

    BUSINESS_TEAM_SUPERVISOR = if BaseRedis.key_exists?(Redis::RedisKeys::INSIGHTS_ROLE_FRICTION)
      BUSINESS_TEAM_AGENT + FREDDY_INSIGHTS_PRIVILEGES + BUSINESS_TEAM_SUPERVISOR_REPORT_PRIVILEGES + [
        :reorder_ticket_tasks,
        :edit_ticket_tasks_dependency,
        :cancel_ticket_approvals,
        :view_manage_knowledge_cues,
        :manage_checklist,
        :publish_article_template,
        :delete_article_template
      ]
    else
      BUSINESS_TEAM_AGENT + BUSINESS_TEAM_SUPERVISOR_REPORT_PRIVILEGES + [
        :reorder_ticket_tasks,
        :edit_ticket_tasks_dependency,
        :cancel_ticket_approvals,
        :view_manage_knowledge_cues,
        :manage_checklist,
        :publish_article_template,
        :delete_article_template
      ]
    end

    PERMISSION_TOKENS = [
      [0, :all, :all_tickets, :ticket],
      [1, :group, :group_tickets, :ticket],
      [2, :assigned, :assigned_tickets, :ticket],
      [3, :all, :all_problems, :problem],
      [4, :group, :group_problems, :problem],
      [5, :assigned, :assigned_problems, :problem],
      [6, :all, :all_changes, :change],
      [7, :group, :group_changes, :change],
      [8, :assigned, :assigned_changes, :change],
      [9, :all, :all_releases, :release],
      [10, :group, :group_releases, :release],
      [11, :assigned, :assigned_releases, :release],
      [12, :all, :all_assets, :asset],
      [13, :group, :group_assets, :asset],
      [14, :all, :all_solutions, :solution],
      [15, :group, :group_solutions, :solution],
      [16, :assigned, :assigned_solutions, :solution],
      [17, :all, :all_contracts, :contract],
      [18, :group, :group_contracts, :contract],
      [19, :assigned, :assigned_contracts, :contract],
      [20, :assigned, :assigned_assets, :asset],
      [21, :spec_group, :spec_group_tickets, :ticket],
      [22, :spec_group, :spec_group_problems, :problem],
      [23, :spec_group, :spec_group_changes, :change],
      [24, :spec_group, :spec_group_releases, :release],
      [25, :spec_group, :spec_group_assets, :asset],
      [26, :spec_group, :spec_group_solutions, :solution],
      [27, :spec_group, :spec_group_contracts, :contract],
      [28, :all, :all_journey_requests, :journey_request],
      [29, :group, :group_journey_requests, :journey_request],
      [30, :assigned, :assigned_journey_requests, :journey_request],
      [31, :spec_group, :spec_group_journey_requests, :journey_request],
      [32, :all, :all_adm_bsm_ags, :adm_bsm_ag],
      [33, :group, :group_adm_bsm_ags, :adm_bsm_ag],
      [34, :spec_group, :spec_group_adm_bsm_ags, :adm_bsm_ag],
      [35, :assigned, :assigned_adm_bsm_ags, :adm_bsm_ag],
      [36, :all, :all_adm_bsm_bss, :adm_bsm_bs],
      [37, :group, :group_adm_bsm_bss, :adm_bsm_bs],
      [38, :spec_group, :spec_group_adm_bsm_bss, :adm_bsm_bs],
      [39, :assigned, :assigned_adm_bsm_bss, :adm_bsm_bs]
    ]

    # Please add the privileges for which scope applies, if the priv is not added here, the scope check for the priv might get missed
    privileges_yaml = YAML::load_file(Rails.root.join('config/privileges.yml'))
    ALL_PRIVILEGES = privileges_yaml[:privileges].transform_keys!(&:to_s).freeze
    SCOPED_PRIV = privileges_yaml[:scoped_privileges]
    UNSCOPED_PRIV = PRIVILEGES.keys - SCOPED_PRIV.map(&:to_sym)
    ACCOUNT_LEVEL_PRIV = privileges_yaml[:global_privileges]
    # ESM: cleanup
    # these privileges do not have any resource associated with them etc
    INVALID_PRIVILEGES = PRIVILEGES_BY_NAME - ABILITIES.values.flatten.map(&:name).uniq
    # adding manage agent availability for admin roles for Business agents
    ALLOW_PRIVILEGES = [:manage_agent_availability]

    # these privileges are added explicitly since it isn't available in privileges.rb
    # export_tickets can be removed on flags cleanup
    # Checklist template + ticket checklist privileges: same gap as other entries — not in Authority
    # ABILITIES aggregation, so they would be stripped in business workspaces without being listed here.
    ACCESSIBLE_BUSINESS_WORKSPACE_PRIVILEGES = CHECKLIST_TEMPLATE_PRIVILEGES + [:edit_note_own, :delete_service_item_fields, :cancel_ticket_approvals, :resolution_notes_generator, :export_tickets, :export_ci, :edit_journey_requests, :cancel_journey_requests, :delete_journey_requests, :manage_restricted_field_group_placeholders, :manage_agent_load, :view_adm_bsm_ag, :create_adm_bsm_ag, :edit_adm_bsm_ag, :delete_adm_bsm_ag, :view_adm_bsm_bs, :create_adm_bsm_bs, :edit_adm_bsm_bs, :delete_adm_bsm_bs, :manage_checklist]

    BUSINESS_WORKSPACE_PRIVILEGES = ABILITIES.values.flatten.map(&:name).uniq - UNACCESSIBLE_BUSINESS_WORKSPACE_PRIVILEGES + ACCESSIBLE_BUSINESS_WORKSPACE_PRIVILEGES

    BUSINESS_AGENT_IT_WS_PRIVILEGES = BUSINESS_AGENT_PRIVILEGES_BY_NAME - UNACCESSIBLE_IT_WS_PRIVS_FOR_BUSINESS_AGENT

    REPORT_PRIVILEGES_NAMES = REPORT_PRIVILEGES.keys.map(&:to_s)
    ESM_DATA_ACCESS_REPORT_PRIVILEGES = REPORT_PRIVILEGES_NAMES - ESM_ADMIN_PRIVILEGES
    ESM_DATA_ACCESS_PRIVILEGES = (ALL_PRIVILEGES.keys - ESM_ADMIN_PRIVILEGES + ESM_DATA_ACCESS_REPORT_PRIVILEGES).map(&:to_s).freeze
    PERMISSION_TOKENS_BY_KEY = Hash[PERMISSION_TOKENS.map { |i| [i[0], i[2]] }]
    PERMISSION_KEYS_BY_TOKEN = PERMISSION_TOKENS_BY_KEY.invert

    PERMISSION_TOKENS_BY_SCOPE = Hash[PERMISSION_TOKENS.map { |i| [i[0], i[1]] }] # Shouldn't invert this
    PERMISSION_TOKENS_BY_MOD = Hash[PERMISSION_TOKENS.map { |i| [i[0], i[3]] }] # Shouldn't invert this

    # Ensuring that only single constant has to be changed in case any changes are needed.
    # PERMISSION_TOKENS or it's derivatives for all transformations
    # MODULE_SCOPE_MAP = {
    #    ticket:   [0, 1, 2, 21],
    #    problem:  [3, 4, 5, 22],
    #    change:   [6, 7, 8, 23],
    #    release:  [9, 10, 11, 24],
    #    asset:    [12, 13, 20, 25],
    #    solution: [14, 15, 16, 26],
    #    contract: [17, 18, 19, 27]
    #  }
    MODULE_SCOPE_MAP = PERMISSION_TOKENS_BY_MOD.each_with_object({}) { |(scope_val, mod), res| res[mod] = res.fetch(mod, []).push(scope_val) }.freeze
    MODULE_SCOPE_MASK_MAP = MODULE_SCOPE_MAP.transform_values { |scope_val_arr| scope_val_arr.inject(0) { |itr, scope_val| itr | 2**scope_val } }.freeze

    # This hash is used to set scopes while creating roles during signup.
    ALL_SCOPE_PERMISSION_MAP = {
      manage_tickets: PERMISSION_KEYS_BY_TOKEN[:all_tickets],
      view_problems: PERMISSION_KEYS_BY_TOKEN[:all_problems],
      view_changes: PERMISSION_KEYS_BY_TOKEN[:all_changes],
      view_releases: PERMISSION_KEYS_BY_TOKEN[:all_releases],
      view_ci: PERMISSION_KEYS_BY_TOKEN[:all_assets],
      view_adm_bsm_ag: PERMISSION_KEYS_BY_TOKEN[:all_adm_bsm_ags],
      view_adm_bsm_bs: PERMISSION_KEYS_BY_TOKEN[:all_adm_bsm_bss],
      publish_solution: PERMISSION_KEYS_BY_TOKEN[:all_solutions],
      delete_solution: PERMISSION_KEYS_BY_TOKEN[:all_solutions],
      view_contracts: PERMISSION_KEYS_BY_TOKEN[:all_contracts]
    }

    ESM_REPORT_PRIVILEGE_ROLES = [Itil::RolesConstants::IT_AGENT_ROLE_NAME, Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, Itil::RolesConstants::BUSINESS_AGENT_ROLE_NAME, Itil::RolesConstants::B_TEAM_SUPERVISOR]
    DEFAULT_CORE_ROLES = [
      [ "Account Admin", ACCOUNT_ADMINISTRATOR, "Has complete control over the service desk including access to Account or Billing related information, and receives Invoices.", ACCOUNT_ADMIN_REPORT_PRIVILEGES],
      [ "Admin", ADMINISTRATOR, "Can configure all features through the Admin tab, but is restricted from viewing Account or Billing related information.", ADMINISTRATOR_REPORT_PRIVILEGES],
      [ "SD Supervisor", SUPERVISOR, "Can perform all agent related activities and access reports, but cannot access or change configurations in the Admin tab.", SUPERVISOR_REPORT_PRIVILEGES],
      [ "SD Agent", AGENT, "Can log, view, reply, update and resolve tickets and manage contacts.", AGENT_REPORT_PRIVILEGES]
    ]

    ESM_CORE_ROLES = [
      ['Account Admin', ACCOUNT_ADMIN_ESM, 'Has complete admin control over the service desk including access to account or billing related information', ACCOUNT_ADMIN_ESM_REPORT_PRIVILEGES, Role::ROLE_TYPES[:admin]],
      [Itil::RolesConstants::IT_AGENT_ROLE_NAME, IT_AGENT, 'Can perform all non-admin actions except reporting', [], Role::ROLE_TYPES[:data]],
      [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, IT_SUPERVISOR, 'Can perform all non-admin actions', IT_SUPERVISOR_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]]
    ]

    # ESM:cleanup Once all accounts are migrated to esm only these 4 roles constant will be needed all other roles constant can be cleaned up
    # required roles [ESSENTIAL_CORE_ROLES, ESSENTIALS_DEFAULT_ROLES, GENERIC_SIGNUP_ROLES, GENERIC_SIGNUP_ITSM_ROLES]
    ESSENTIAL_CORE_ROLES = [
      ['Account Admin', ACCOUNT_ADMIN_ESM, 'Has complete admin control over the service desk including access to account or billing related information', ACCOUNT_ADMIN_ESM_REPORT_PRIVILEGES, Role::ROLE_TYPES[:admin]],
      [Itil::RolesConstants::BUSINESS_AGENT_ROLE_NAME, BUSINESS_TEAM_AGENT, 'Can work on Tickets, Projects, Solutions, and Announcements. Cannot view reports', [], Role::ROLE_TYPES[:data]]
    ]

    ESSENTIALS_DEFAULT_ROLES = [
      [ Itil::RolesConstants::B_TEAM_SUPERVISOR, BUSINESS_TEAM_SUPERVISOR, 'Can work on Tickets, Projects, Solutions, and Announcements. Can view and manage reports', BUSINESS_TEAM_SUPERVISOR_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Project Manager", (FR_PM_PROJECT_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can view, create and manage projects", PM_PROJECT_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Project Member", (FR_PM_PROJECT_MEMBER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can view and work on projects", PM_PROJECT_MEMBER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::ONBOARDING_SUPERVISOR, BUSINESS_TEAM_SUPERVISOR_ONBOARDING_PRIVILEGES, 'Can view all Onboarding Requests', [], Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::OFFBOARDING_SUPERVISOR, BUSINESS_TEAM_SUPERVISOR_OFFBOARDING_PRIVILEGES, Itil::RolesConstants::OFFBOARDING_SUPERVISOR_DESCRIPTION, [], Role::ROLE_TYPES[:data]]
    ]

    GENERIC_SIGNUP_ROLES = [
      ['Account Admin', ACCOUNT_ADMIN_ESM, 'Has complete admin control over the service desk including access to account or billing related information', ACCOUNT_ADMIN_ESM_REPORT_PRIVILEGES, Role::ROLE_TYPES[:admin]],
      [Itil::RolesConstants::IT_AGENT_ROLE_NAME, IT_AGENT, 'Can perform all non-admin actions except reporting', [], Role::ROLE_TYPES[:data]],
      [Itil::RolesConstants::BUSINESS_AGENT_ROLE_NAME, BUSINESS_TEAM_AGENT, 'Can work on Tickets, Projects, Solutions, and Announcements. Cannot view reports', [], Role::ROLE_TYPES[:data]]
    ]

    JOURNEY_ROLES = [
      [ Itil::RolesConstants::JOURNEY_ADMIN, JOURNEY_ADMIN_PRIVILEGES, 'Has complete control over creating Journeys.', [], Role::ROLE_TYPES[:admin]],
      [ Itil::RolesConstants::JOURNEY_REQ_OWNER, JOURNEY_REQ_OWNER_PRIVILEGES, 'Can work on Journey Requests.', [], Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR, JOURNEY_REQ_SUPERVISOR_PRIVILEGES, 'Can perform all non-admin actions for Journey Requests.', JOURNEY_REQ_SUPERVISOR_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]]
    ]

    GENERIC_SIGNUP_ITSM_ROLES = [
      [Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME, IT_SUPERVISOR, 'Can perform all non-admin actions', IT_SUPERVISOR_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Problem Manager", (PROBLEM_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, view and create change and have full access for problem module", PROBLEM_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Change Manager", (CHANGE_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, view and create problem release and have full access for change module", CHANGE_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Release Manager", (RELEASE_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, view and create change and have full access for release module", RELEASE_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Configuration Manager", (CMDB_ADMIN - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, view problem, change, release and have full access for CMDB module", CMDB_ADMIN_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Contract Manager", (CONTRACT_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, view problem, change and have full access for Contract module", CONTRACT_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "IT Ops Agent", (IT_OPS_AGENT - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, can view and manage alerts", IT_OPS_AGENT_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Project Manager", (FR_PM_PROJECT_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can view, create and manage projects", PM_PROJECT_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Project Member", (FR_PM_PROJECT_MEMBER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can view and work on projects", PM_PROJECT_MEMBER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Procurement Manager", (PROCUREMENT_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities and perform all activities on Purchase Order", PROCUREMENT_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::B_TEAM_SUPERVISOR, BUSINESS_TEAM_SUPERVISOR, 'Can work on Tickets, Projects, Solutions, and Announcements. Can view and manage reports', BUSINESS_TEAM_SUPERVISOR_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::ONBOARDING_SUPERVISOR, BUSINESS_TEAM_SUPERVISOR_ONBOARDING_PRIVILEGES, 'Can view all Onboarding Requests', [], Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::OFFBOARDING_SUPERVISOR, BUSINESS_TEAM_SUPERVISOR_OFFBOARDING_PRIVILEGES, Itil::RolesConstants::OFFBOARDING_SUPERVISOR_DESCRIPTION, [], Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, Itil::RolesConstants::EXECUTIVE_INSIGHTS, 'Grants access to AI-powered strategic insights, %{ticket} reporting, and read-only %{ticket} visibility. Ideal for leadership.', Itil::RolesConstants::EXECUTIVE_INSIGHTS_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]]
    ]

    OTHER_DEFAULT_ROLES = [
      [ "Problem Manager", PROBLEM_MANAGER, "Can perform all agent related activities, view and create change and have full access for problem module", PROBLEM_MANAGER_REPORT_PRIVILEGES],
      [ "Change Manager", CHANGE_MANAGER, "Can perform all agent related activities, view and create problem release and have full access for change module", CHANGE_MANAGER_REPORT_PRIVILEGES],
      [ "Release Manager", RELEASE_MANAGER, "Can perform all agent related activities, view and create change and have full access for release module", RELEASE_MANAGER_REPORT_PRIVILEGES],
      [ "Configuration Manager", CMDB_ADMIN, "Can perform all agent related activities, view problem, change, release and have full access for CMDB module", CMDB_ADMIN_REPORT_PRIVILEGES],
      [ "Contract Manager", CONTRACT_MANAGER, "Can perform all agent related activities, view problem, change and have full access for Contract module", CONTRACT_MANAGER_REPORT_PRIVILEGES],
      [ "IT Ops Agent", IT_OPS_AGENT, "Can perform all agent related activities, can view and manage alerts", IT_OPS_AGENT_REPORT_PRIVILEGES],
      [ "Project Manager", FR_PM_PROJECT_MANAGER, "Can view, create and manage projects", PM_PROJECT_MANAGER_REPORT_PRIVILEGES],
      [ "Project Member", FR_PM_PROJECT_MEMBER, "Can view and work on projects", PM_PROJECT_MEMBER_REPORT_PRIVILEGES],
      [ "Procurement Manager", PROCUREMENT_MANAGER, "Can perform all agent related activities and perform all activities on Purchase Order", PROCUREMENT_MANAGER_REPORT_PRIVILEGES]
    ]

    OTHER_DEFAULT_ESM_ROLES = [
      [ "Problem Manager", (PROBLEM_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, view and create change and have full access for problem module", PROBLEM_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Change Manager", (CHANGE_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, view and create problem release and have full access for change module", CHANGE_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Release Manager", (RELEASE_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, view and create change and have full access for release module", RELEASE_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Configuration Manager", (CMDB_ADMIN - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, view problem, change, release and have full access for CMDB module", CMDB_ADMIN_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Contract Manager", (CONTRACT_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, view problem, change and have full access for Contract module", CONTRACT_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "IT Ops Agent", (IT_OPS_AGENT - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities, can view and manage alerts", IT_OPS_AGENT_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Project Manager", (FR_PM_PROJECT_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can view, create and manage projects", PM_PROJECT_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Project Member", (FR_PM_PROJECT_MEMBER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can view and work on projects", PM_PROJECT_MEMBER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ "Procurement Manager", (PROCUREMENT_MANAGER - ESM_ADMIN_PRIVILEGES_AS_SYM), "Can perform all agent related activities and perform all activities on Purchase Order", PROCUREMENT_MANAGER_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::BUSINESS_AGENT_ROLE_NAME, BUSINESS_TEAM_AGENT, 'Can work on Tickets, Projects, Solutions, and Announcements. Cannot view reports', [], Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::B_TEAM_SUPERVISOR, BUSINESS_TEAM_SUPERVISOR, 'Can work on Tickets, Projects, Solutions, and Announcements. Can view and manage reports', BUSINESS_TEAM_SUPERVISOR_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::ONBOARDING_SUPERVISOR, BUSINESS_TEAM_SUPERVISOR_ONBOARDING_PRIVILEGES, 'Can view all Onboarding Requests', [], Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::OFFBOARDING_SUPERVISOR, BUSINESS_TEAM_SUPERVISOR_OFFBOARDING_PRIVILEGES, Itil::RolesConstants::OFFBOARDING_SUPERVISOR_DESCRIPTION, [], Role::ROLE_TYPES[:data]],
      [ Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, Itil::RolesConstants::EXECUTIVE_INSIGHTS, 'Grants access to AI-powered strategic insights, %{ticket} reporting, and read-only %{ticket} visibility. Ideal for leadership.', Itil::RolesConstants::EXECUTIVE_INSIGHTS_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]]
    ]

    CO_PILOT_ROLE = [ Itil::RolesConstants::FREDDY_AI_ROLE_NAME, FREDDY_AI_PRIVILEGES, 'Has access to Freddy Copilot generative AI assistance capabilities.', FREDDY_AI_PRIVILEGES, Role::ROLE_TYPES[:data]]

    INSIGHTS_ROLE = [ Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME, FREDDY_INSIGHTS_PRIVILEGES, 'Has access to Freddy Insights generative AI-powered performance analysis.', FREDDY_INSIGHTS_PRIVILEGES, Role::ROLE_TYPES[:data]]

    FREDDY_LEGACY_ROLE = [ Itil::RolesConstants::FREDDY_LEGACY_ROLE_NAME, FREDDY_MIGRATION_PRIVILEGES, 'Has access to machine learning-based intelligent recommendations such as ticket field suggester and similar incident suggester.', FREDDY_MIGRATION_PRIVILEGES, Role::ROLE_TYPES[:data]]

    WORKSPACE_ADMIN_ROLE = [WORKSPACE_ADMIN_ROLE_NAME, WORKSPACE_ADMIN_PRIVILEGES, WORKSPACE_ADMIN_ROLE_NAME, WORKSPACE_ADMIN_REPORT_PRIVILEGES, Role::ROLE_TYPES[:admin]]

    # default roles names which have report privileges
    REPORT_PRIVILEGES_ROLES_NAMES = (Helpdesk::Roles::DEFAULT_CORE_ROLES + Helpdesk::Roles::OTHER_DEFAULT_ROLES + Helpdesk::Roles::OTHER_DEFAULT_ESM_ROLES).select { |default_role| default_role[3].any? }.map { |r| r[0] }.freeze

    ESSENTIALS_REPORT_PRIVILEGES_ROLES_NAMES = (Helpdesk::Roles::ESSENTIAL_CORE_ROLES + Helpdesk::Roles::ESSENTIALS_DEFAULT_ROLES).select { |default_role| default_role[3].any? }.map { |r| r[0] }.freeze

    WORKSPACE_LEVEL_ELEVATED_PERMISSION = [:create_problems, :create_changes, :create_releases, :view_purchase_orders, :create_and_edit_purchase_orders, :delete_purchase_orders, :create_announcements, :edit_announcements, :delete_announcements, :manage_solutions, :view_alerts, :manage_alerts, :manage_group_members_workload, :manage_project_members_workload]

    WORKSPACE_SCOPE_ACCOUNT_LEVEL_ELEVATED_PERMISSION = [:view_contacts, :view_department, :view_agents, :view_roles]

    BLOCKED_PERMISSIONS = [:admin_tasks, :manage_account, :manage_configuration_settings, :manage_department, :delete_department, :manage_contacts, :assume_contact_identity, :delete_contact, :manage_all_projects, :configure_financial_management, :manage_roles]

    WORKSPACE_LEVEL_REPORT_ELEVATED_PERMISSIONS = [:analytics_view_tickets, :analytics_edit_tickets, :analytics_manage_tickets, :analytics_view_problems, :analytics_edit_problems, :analytics_manage_problems, :analytics_view_changes, :analytics_edit_changes,
                                   :analytics_manage_changes, :analytics_view_releases, :analytics_edit_releases, :analytics_manage_releases, :analytics_view_assets, :analytics_edit_assets, :analytics_manage_assets, :analytics_view_tasks,
                                   :analytics_edit_tasks, :analytics_manage_tasks, :analytics_view_groups, :analytics_edit_groups, :analytics_manage_groups,
                                   :analytics_view_timesheets, :analytics_edit_timesheets, :analytics_manage_timesheets, :analytics_view_alerts, :analytics_edit_alerts, :analytics_manage_alerts,
                                   :analytics_view_orchestration, :analytics_edit_orchestration, :analytics_manage_orchestration, :analytics_view_contracts,
                                   :analytics_edit_contracts, :analytics_manage_contracts, :analytics_view_purchase_orders, :analytics_edit_purchase_orders, :analytics_manage_purchase_orders, :analytics_view_software, :analytics_edit_software, :analytics_manage_software,
                                   :analytics_view_oncall, :analytics_edit_oncall, :analytics_manage_oncall, :analytics_view_services, :analytics_edit_services, :analytics_manage_services]

    FREDDY_ACCOUNT_ELEVATED_PERMISSIONS = [:ai_freddy_insights]

    ACCOUNT_LEVEL_ELEVATED_PERMISSION = [:view_projects, :work_on_projects, :manage_own_projects, :view_solutions, :delete_own_projects, :delete_all_projects, :view_agents, :view_roles, :view_contacts, :view_department, :view_journeys, :create_journeys, :edit_journeys, :delete_journeys, :view_adm_bsm_ag, :create_adm_bsm_ag, :edit_adm_bsm_ag, :delete_adm_bsm_ag] + Helpdesk::Roles::FREDDY_ACCOUNT_ELEVATED_PERMISSIONS

    REPORT_BLOCKED_PERMISSIONS = [:analytics_view_virtual_agent, :analytics_edit_virtual_agent, :analytics_manage_virtual_agent]

    ACCOUNT_LEVEL_REPORT_ELEVATED_PERMISSIONS = [:analytics_view_users, :analytics_edit_users, :analytics_manage_users, :analytics_view_departments, :analytics_edit_departments, :analytics_manage_departments, :view_manage_project_task_reports]

    ESM_CLOUD_UNACCESSIBLE_ITIL_ONLY_PRIVS = [ :analytics_view_oncall, :analytics_edit_oncall, :analytics_manage_oncall, :view_purchase_orders, :create_and_edit_purchase_orders, :delete_purchase_orders ]
    ESM_CLOUD_UNACCESSIBLE_PRIVS = UNACCESSIBLE_BUSINESS_WORKSPACE_PRIVILEGES + ESM_CLOUD_UNACCESSIBLE_ITIL_ONLY_PRIVS
    # MI: Will be picked up when Roles & Permissions - Seed role story
    # MAJOR_INCIDENT_MANAGER_BA_PERMISSIONS = ["Major Incident Manager", (Helpdesk::Roles::BUSINESS_TEAM_AGENT + MAJOR_INCIDENT_MANAGER), "Can perform all agent related activities, view and create change, problem and can fully manage the life cycle of major incidents"]
  end
end
