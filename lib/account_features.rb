# frozen_string_literal: true

module AccountFeatures
  PLANS_AND_FEATURES = {
    sprout: {features: [:scenario_automations, :business_hours, :cmdb, :cmdb_custom_reporting, :multi_timezone, :multi_language]},

    blossom: {
      features: [:forums, :surveys, :timesheets, :custom_domain, :multiple_emails, :advanced_reporting, :scheduler, :finance,
                 :msp_enable, :freshplug_plugin, :related_tickets, :yammer_plugin, :ticket_custom_reporting, :dynamic_sections,
                 :helpdesk_restriction_toggle, :fa_developer, :auto_refresh, :collaboration],
      inherits: [:sprout]
    },

    garden: {
      features: [:customer_slas, :customer_olas, :multiple_business_hours, :css_customization, :layout_customization,
                 :custom_roles, :enterprise_reporting, :dynamic_content, :itil_modules, :itil_custom_reporting,
                 :priority_matrix, :form_templates, :delegate_approvals, :solution_approvals, :business_rules],
      inherits: [:blossom]
    },

    estate: {
      features: [:round_robin, :gamification, :gamification_enable, :custom_ssl, :service_catalog, :collision, :mailbox,
                 :freshvisuals, :request_for_change, :team_dashboard, :business_object],
      inherits: [:garden]
    },
    forest: {
      features: [:whitelisted_ips, :audit_log, :sandbox_display, :agent_assignability, :cab_meeting, :advanced_access_control],
      inherits: [:estate]
    },

    blossomfeb2018: {
      features: [:forums, :custom_domain, :advanced_reporting, :enterprise_reporting, :surveys, :scheduler,
                 :freshplug_plugin, :related_tickets, :yammer_plugin, :multi_timezone, :multi_language, :dynamic_sections, :fa_developer,
                 :auto_refresh, :collaboration, :scenario_automations, :business_hours, :gamification, :gamification_enable]
    },

    gardenfeb2018: {
      features: [:customer_slas, :customer_olas, :multiple_business_hours,
                 :dynamic_content, :service_catalog, :cmdb, :sprout, :multiple_emails,
                 :priority_matrix, :form_templates, :timesheets, :collision, :finance,
                 :msp_enable, :cmdb_custom_reporting, :ticket_custom_reporting, :helpdesk_restriction_toggle, :delegate_approvals,
                 :solution_approvals, :business_rules],
      inherits: [:blossomfeb2018]
    },

    estatefeb2018: {
      features: [:round_robin, :custom_ssl, :css_customization, :layout_customization,
                 :mailbox, :itil_modules, :itil_custom_reporting, :custom_roles, :freshvisuals,
                 :request_for_change, :team_dashboard, :business_object],
      inherits: [:gardenfeb2018]
    },

    forestfeb2018: {
      features: [:whitelisted_ips, :audit_log, :sandbox_display, :agent_assignability, :cab_meeting, :advanced_access_control],
      inherits: [:estatefeb2018]
    },

    starter: {
      features: [:forums, :mailbox, :multiple_emails, :custom_domain, :advanced_reporting, :enterprise_reporting, :surveys, :scheduler,
                 :freshplug_plugin, :related_tickets, :yammer_plugin, :dynamic_sections, :fa_developer,
                 :auto_refresh, :collaboration, :scenario_automations, :business_hours, :gamification,

                 :gamification_enable, :round_robin, :custom_roles, :custom_ssl, :multi_timezone, :multi_language, :dynamic_content, :workflow_orchestration, :solution_folder_hierarchy, :work_schedule,
                 :secret_groups]
    },

    growth: {
      features: [:customer_slas, :customer_olas, :multiple_business_hours,
                 :service_catalog,
                 :priority_matrix, :form_templates, :timesheets, :collision, :finance,
                 :msp_enable, :cmdb_custom_reporting, :ticket_custom_reporting, :helpdesk_restriction_toggle,
                 :delegate_approvals, :solution_approvals, :business_rules, :employee_onboarding,
                 :css_customization, :layout_customization, :kbase_multilingual, :oncall_scheduling, :offboarding,
                 :home_page_designer, :approval_page_customization, :formula_attachment_fields, :chat_ai_agent],
      inherits: [:starter]
    },

    pro: {
      features: [:itil_modules, :itil_custom_reporting, :freshvisuals, :request_for_change, :cab_meeting,
                 :whitelisted_ips, :team_dashboard, :agent_assignability, :advanced_access_control, :display_alert_management,
                 :service_awareness, :business_object, :major_incident, :status_page, :workload_management, :predictive_intelligence, :ml_tfs,
                 :connector_apps, :esign_usage, :devops_platform, :journeys, :subflows, :loop_blocks, :kbase_insights, :rte_fields, :multiple_portals_itsm],
      inherits: [:growth]
    },

    enterprise: {
      features: [:audit_log, :sandbox_display, :virtual_agent, :kbase_insights, :instance_management, :sas, :freddy_insights, :executive_insights_role],
      inherits: [:pro]
    },
    core: {
      features: [:forums, :mailbox, :multiple_emails, :custom_domain, :surveys, :related_tickets, :auto_refresh, :dynamic_sections, :business_hours,
                 :multiple_business_hours, :round_robin, :custom_roles, :custom_ssl, :multi_timezone, :multi_language,
                 :dynamic_content, :solution_folder_hierarchy, :timesheets, :secret_groups, :customer_slas, :customer_olas,
                 :kbase_multilingual, :freshplug_plugin, :yammer_plugin, :fa_developer, :team_dashboard, :formula_attachment_fields, :workflow_orchestration,
                 :solution_approvals, :css_customization, :layout_customization, :agent_assignability, :advanced_access_control, :scheduler, :workflow, :collision, :priority_matrix, :form_templates, :business_rules, :service_catalog, :delegate_approvals]
    },
    businessteampro: {
      features: [ :workflow, :freshvisuals, :ticket_custom_reporting, :advanced_access_control, :service_catalog, :agent_assignability,
                  :fr_project, :layout_customization, :css_customization,
                  :delegate_approvals, :solution_approvals, :approval_page_customization, :business_rules, :multiple_business_hours, :form_templates, :timesheets,
                  :customer_slas, :customer_olas, :collision, :home_page_designer, :helpdesk_restriction_toggle,
                  :journeys, :kbase_insights, :kbase_multilingual, :business_object, :esign_usage, :team_dashboard, :connector_apps, :multiple_portals_itsm, :chat_ai_agent],
      inherits: [:starter]
    },
    it_infra_mgmt_growth: {
      features: [:hardware_asset_management]
    },
    it_infra_mgmt_pro: {
      features: [:software_asset_management, :purchase_order, :contract],
      inherits: [:it_infra_mgmt_growth]
    },
    it_infra_mgmt_enterprise: {
      features: [:power_monitoring],
      inherits: [:it_infra_mgmt_pro]
    }
  }.deep_freeze
  # Features Lost list during downgrade will be shown in the same order in which features are listed here.
  # Default feature when creating account has been made true :surveys & ::survey_links $^&WE^%$E

  SELECTABLE_FEATURES = {
    multiple_portals: false,
    open_solutions: true, auto_suggest_solutions: true, portal_requester_search: false,
    anonymous_tickets: true, survey_links: true, google_signin: true,
    signup_link: true, captcha: false , portal_cc: false,
    personalized_email_replies: false, scoreboard: false, agent_collision: false, cascade_dispatchr: false,
    id_less_tickets: false, reply_to_based_tickets: true, msp_plugin: false, poll_activities: false,
    report_field_regenerate: false, redis_display_id: true, reports_regenerate_data: false,
    exclude_alert_type_reports: false,
    client_debugging: false, sort_by_customer_response: false, ad_user_delete_sync: false, ad_user_disable_sync: false, snmp_discovery_skip_match_ip: false, discovery_daily_audit: false,
    domain_filter: false, ticket_api_resolved_time: false, private_inline: false, single_session_per_user: false, salesforce_sync: false,
    default_category: true, export_limit_extension_a: false, department_search: false, restricted_helpdesk: false, cti: false, marketplace: true, workflow: false,
    auto_ticket_impact_switch: true, data_centre_hosting: false, factory_reports: true, change_management: false,
    custom_dashboard: false, sandbox: false,
    maintenance_cost: false, custom_translations: false, multi_account_msp: false, email_spam_enabled: true,
    alert_management: false, saas_app_management: false, saas_app_management_trial: false, discovery_auto_assignment: false, discover_linux_sw: false,
    attachments_from_cdn: true, fr_project: false, project: false, workflow_orchestration: false, freshrelease: false,
    kbase_insights_onboard: false, display_alert_intelligence: false, requester_share_tickets: true, system_trigger_workflow: false,
    business_agent_addon_trial: false, instance_management_enable: false, freddy_copilot: false, freddy_legacy: false, itam_mac_model_identifier: true, journeys: false, route_iq: false,
    employee_onboarding: false, skill_based_routing: false, freddy_skillsets: false
  }.freeze

  MSP_SELECTABLE_FEATURES = {
    multiple_portals: true,
    redis_display_id: true,
    default_category: true,
    attachments_from_cdn: true,
    requester_share_tickets: true,
    department_search: true
  }.freeze

  ITIM_SELECTABLE_FEATURES = {
  }.freeze

  ITAM_SELECTABLE_FEATURES = {
    cmdb: false,
    purchase_order: false,
    contract: false
  }

  ALL_ACCOUNT_FEATURES = PLANS_AND_FEATURES.values.map { |hash| hash.values }.flatten.uniq + SELECTABLE_FEATURES.keys
  # Features available to all plans, no gate check needed.
  API_NON_GATED_FEATURES = %w[
    ticket conversation approval requester agent
    agent_group requester_group location department
    solution_category solution_folder solution_article
    employee_onboarding custom_object canned_response workspace
  ].freeze
  # Maps API feature names to their required feature gate symbols.
  # All listed features must be enabled on the account.
  # Mapping is based on singularised name of modules in Freshservice Public documentation
  API_GATED_FEATURE_MAPPING = {
    'problem'          => [:itil_modules],
    'change'           => [:itil_modules],
    'release'          => [:itil_modules],
    'cab'              => [:itil_modules],
    'agent_role'       => [:custom_roles],
    'product'          => [:cmdb],
    'vendor'           => [:cmdb],
    'asset'            => [:cmdb],
    'asset_type'       => [:cmdb],
    'software'         => [:cmdb],
    'alert'            => [:alert_management],
    'purchase_order'   => [:purchase_order],
    'contract'         => [:contract, :cmdb],
    'business_hour'    => [:multiple_business_hours],
    'project'          => [:project],
    'service_catalog'  => [:service_catalog],
    'announcement'     => [:forums],
    'employee_offboarding' => [:offboarding],
    'journey'              => [:journeys],
    'oncall_management'    => [:oncall_scheduling],
    'post_incident_report' => [:major_incident],
    'sla_policy'        => [:customer_slas, :itil_modules],
    'audit_log'         => [:audit_log],
    'status_page'       => [:status_page],
    'delegation'        => [:delegate_approvals],
  }.freeze

  # Features in ALL_ACCOUNT_FEATURES that do NOT have public /api/v2/ endpoints.
  # When adding a new feature to PLANS_AND_FEATURES or SELECTABLE_FEATURES:
  #   - If it gates a public API endpoint, add it to API_GATED_FEATURE_MAPPING
  #   - If it has a non-gated public API endpoint, add it to API_NON_GATED_FEATURES
  #   - Otherwise, add it here
  IGNORE_FEATURES = %i[
    ad_user_delete_sync ad_user_disable_sync advanced_access_control advanced_reporting
    agent_assignability agent_collision anonymous_tickets approval_page_customization
    attachments_from_cdn auto_refresh auto_suggest_solutions auto_ticket_impact_switch
    blossom blossomfeb2018 business_agent_addon_trial business_hours business_object
    business_rules cab_meeting captcha cascade_dispatchr change_management
    client_debugging cmdb_custom_reporting collaboration collision connector_apps
    css_customization cti custom_dashboard custom_domain custom_ssl custom_translations
    customer_olas data_centre_hosting default_category department_search devops_platform
    discover_linux_sw discovery_auto_assignment discovery_daily_audit display_alert_intelligence
    display_alert_management domain_filter dynamic_content dynamic_sections
    email_spam_enabled employee_onboarding enterprise_reporting esign_usage executive_insights_role
    estate estatefeb2018 exclude_alert_type_reports export_limit_extension_a
    fa_developer factory_reports finance form_templates formula_attachment_fields
    fr_project freddy_copilot freddy_insights freddy_legacy freshplug_plugin
    freshrelease freshvisuals gamification gamification_enable garden gardenfeb2018
    google_signin growth hardware_asset_management helpdesk_restriction_toggle
    home_page_designer id_less_tickets instance_management instance_management_enable
    it_infra_mgmt_growth it_infra_mgmt_pro itam_mac_model_identifier itil_custom_reporting
    kbase_insights kbase_insights_onboard kbase_multilingual layout_customization
    loop_blocks mailbox maintenance_cost marketplace ml_tfs msp_enable msp_plugin
    multi_account_msp multi_language multi_timezone multiple_emails multiple_portals
    open_solutions personalized_email_replies poll_activities portal_cc portal_requester_search
    power_monitoring predictive_intelligence priority_matrix private_inline pro
    redis_display_id related_tickets reply_to_based_tickets report_field_regenerate
    reports_regenerate_data request_for_change requester_share_tickets restricted_helpdesk
    round_robin route_iq rte_fields saas_app_management saas_app_management_trial
    salesforce_sync sandbox sandbox_display sas scenario_automations scheduler
    scoreboard secret_groups service_awareness signup_link single_session_per_user
    skill_based_routing snmp_discovery_skip_match_ip software_asset_management
    solution_approvals solution_folder_hierarchy sort_by_customer_response sprout starter
    subflows survey_links surveys system_trigger_workflow team_dashboard
    ticket_api_resolved_time ticket_custom_reporting timesheets virtual_agent
    whitelisted_ips work_schedule workflow workflow_orchestration workload_management
    yammer_plugin multiple_portals_itsm chat_ai_agent freddy_skillsets
  ].freeze

  IT_WORKSPACE_ONLY_FEATURES = [:itil_modules, :itil_custom_reporting, :priority_matrix, :request_for_change, :oncall_scheduling, :display_alert_management, :alert_management, :cab_meeting, :status_page, :major_incident]
end
