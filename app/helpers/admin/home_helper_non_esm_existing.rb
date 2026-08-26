# frozen_string_literal: true

# New nested layout with old grid items in new ui (Existing accounts)
module Admin::HomeHelperNonEsmExisting
  include Admin::GettingStartedHelper
  ######### Admin Items ########
  def admin_items
    @admin_items ||= begin
      has_admin_tasks = privilege?(:admin_tasks)
      has_manage_contacts = privilege?(:manage_contacts)
      has_manage_email_settings = privilege?(:manage_email_settings)
      {
        email_settings_and_mailboxes: {
          url: '/admin/email_configs',
          privilege: has_manage_email_settings
        },
        freshdesk_contact_center: {
          url: '/admin/phone',
          privilege: has_admin_tasks
        },
        support_portal: {
          url: itil_multiple_portals_path,
          privilege: has_admin_tasks,
          name_key: msp_enabled? ? 'multi-portals' : 'portal',
          one_liner_key: msp_enabled? ? 'support_portal_msp' : 'support_portal'
        },
        feedback_widget: {
          url: admin_widget_config_index_path,
          privilege: has_admin_tasks
        },
        freshchat: {
          url: '/admin/chat',
          privilege: has_admin_tasks
        },
        rebranding: {
          url: rebranding_page,
          privilege: has_admin_tasks
        },
        'customer-fields': {
          url: '/admin/user_fields',
          privilege: has_admin_tasks
        },
        'customer-portal': {
          url: '/admin/portal',
          privilege: has_admin_tasks
        },
        agent: {
          url: '/agents',
          privilege: privilege?(:view_agents),
          pjax: true
        },
        role: {
          url: '/admin/roles',
          privilege: feature?(:custom_roles) && has_admin_tasks
        },
        security: {
          url: '/admin/security',
          privilege: has_admin_tasks
        },
        sla_ola: {
          url: resource_locator('sla_policies', :index),
          privilege: has_admin_tasks,
          new_pill_hide: false
        },
        'business-hours': {
          url: resource_locator('admin_business_calendars', :index),
          privilege: feature?(:business_hours) && has_admin_tasks
        },
        tags: {
          url: '/helpdesk/tags',
          privilege: has_admin_tasks || privilege?(:manage_fields_and_tags)
        },
        supervisor: {
          url: resource_locator('admin_supervisor_rules', :index),
          privilege: privilege?(:manage_supervisor_rules),
          name_key: 'new_admin_supervisor'
        },
        'survey-settings': {
          url: url_generator('/admin/surveys'),
          privilege: current_account.features_included?(:surveys) && (privilege?(:admin_tasks) || privilege?(:manage_customer_satisfaction_surveys)),
          name_key: 'new_admin_survey-settings'
        },
        'gamification-settings': {
          url: '/admin/gamification',
          privilege: current_account.features_included?(:gamification) && (has_admin_tasks || privilege?(:configure_gamification)),
          name_key: 'new_admin_gamification-settings'
        },
        email_commands_setting: {
          url: '/admin/email_commands_settings',
          privilege: privilege?(:manage_email_settings)
        },
        apps: {
          url: get_gallery_url,
          privilege: has_admin_tasks
        },
        account: {
          url: '/account',
          privilege: privilege?(:manage_account)
        },
        billing: {
          url: current_account.subscription_url,
          privilege: privilege?(:manage_account)
        },
        multiple_mailboxes: {
          privilege: feature?(:multiple_emails)
        },
        layout_customization: {
          url: "/admin/portal/#{current_account.main_portal_from_cache.id}/template#layout",
          privilege: feature?(:layout_customization)
        },
        stylesheet_customization: {
          url: "/admin/portal/#{current_account.main_portal_from_cache.id}/template#custom_css",
          privilege: feature?(:css_customization)
        },
        custom_domain_name: {
          privilege: has_admin_tasks
        },
        automatic_ticket_assignment: {
          privilege: feature?(:round_robin)
        },
        create_new_sla: {
          url: resource_locator('sla_policy', :new),
          privilege: feature?(:customer_slas)
        },
        create_new_ola: {
          url: '/helpdesk/ola_policies/new',
          privilege: feature?(:customer_olas)
        },
        cancel_service: {
          url: '/account/cancel'
        },
        add_new_agent: {
          url: '/agents/new'
        },
        add_new_agent_role: {
          url: '/admin/roles/new'
        },
        trusted_ip: {
          privilege:  current_account.features_included?(:whitelisted_ips)
        },
        custom_mailbox: {
          privilege:  current_account.features_included?(:mailbox)
        },
        day_pass: {
          url: '/admin/day_passes',
          privilege: privilege?(:manage_account) && (!current_account.subscription_from_cache.sprout?)
          # Day passes should not be available for sprout. Inorder to avoid queries to subscriptions and subscription_plans tables, we have the feature check
        },
        'email-notifications': {
          url: resource_locator('email_notifications', :index),
          privilege: privilege?(:manage_email_settings)
        },
        'priority-matrix': {
          url: resource_locator('admin_priority_matrices', :index),
          privilege: current_account.features_included?(:priority_matrix) && has_admin_tasks
        },
        'team-huddle': {
          url: '/admin/team_huddle',
          privilege: !Account.current.deprecated_team_huddle? && (!PodConfig['CURRENT_POD'].eql?('podapsouth1') && !Subscription.fetch_by_account_id(current_account.id).sprout? && has_admin_tasks),
        },
        'field-manager': {
          url:  resource_locator('field_templates', :index),
          privilege:  has_admin_tasks || privilege?(:manage_fields_and_tags),
          pjax:  true
        },
        schedules: {
          url: resource_locator('schedules', :index),
          privilege: current_account.features_included?(:scheduler) && privilege?(:schedule_tickets)
        },
        workflow: {
          url: resource_locator('admin_automators', :index),
          privilege: (privilege?(:manage_dispatch_rules) || privilege?(:manage_alert_workflows)) && Account.current.workflow_feature_enabled?
        },
        audit_logs: {
          url: resource_locator('admin_layout_audit_logs', :index),
          privilege: (has_admin_tasks || privilege?(:manage_audit_logs)) && current_account.features_included?(:audit_log)
        },
        employee_onboarding: {
          url: '/admin/employee_onboarding',
          privilege: has_admin_tasks && current_account.features_included?(:employee_onboarding)
        },
        employee_offboarding: {
          url: '/admin/employee_offboarding',
          privilege: has_admin_tasks && current_account.features_included?(:offboarding)
        },
        product_catalogue: {
          url: '/itil/products',
          privilege: manage_cmdb?
        },
        vendors: {
          url: '/itil/vendors',
          privilege: manage_cmdb?
        },
        'vendor-fields': {
          url: '/admin/vendor_fields',
          privilege: manage_cmdb?
        },
        'project-fields': {
          privilege: current_account.fr_pm_enabled? && privilege?(:manage_all_projects),
          ember_route: true,
          url: '/a/admin/project-management/admin-settings/project-form',
        },
        'project-integrations': {
          privilege: !current_account.esm_cloud_type? && current_account.fr_pm_enabled? && privilege?(:manage_all_projects),
          ember_route: true,
          url: '/a/admin/project-management/admin-settings/integrations',
        },
        'import-from-jira': {
          privilege: current_account.fr_pm_enabled? && privilege?(:manage_all_projects),
          ember_route: true,
          url: '/a/admin/project-management/admin-settings/jira-import',
        },
        workload_management: {
          privilege: workload_management_admin?,
          ember_route: true,
          url: '/a/admin/workload-management',
        },
        work_schedules: {
          privilege: workload_management_admin? && current_account.workload_management_enabled?,
          ember_route: true,
          url: '/a/admin/work-schedules'
        },
        application_fields: {
          url: '/admin/application_fields',
          privilege: manage_cmdb?
        },
        saas_management: {
          url: '/admin/saas_management',
          privilege: has_admin_tasks && SubscriptionPlan::SAAS_MANAGEMENT_PLANS.key?(current_account.subscription.plan_id)
        },
        cloud_management: {
          privilege: has_admin_tasks && manage_cmdb?,
          ember_route: true,
          url: '/a/admin/cloud-management'
        },
        discovery_hub: {
          privilege: has_admin_tasks && manage_cmdb?,
          ember_route: true,
          url: '/a/admin/discovery-hub'
        },
        relationship_types: {
          url: '/cmdb/relationship_types',
          privilege: manage_cmdb?
        },
        ci_types: {
          url: '/cmdb/ci_types',
          privilege: manage_cmdb? && !is_assets_enabled?
        },
        asset_types: {
          url: '/cmdb/ci_types',
          privilege: manage_cmdb? && is_assets_enabled?
        },
        locations: {
          url: '/cmdb/locations',
          privilege: privilege?(:manage_configuration_settings) ||
                     (Subscription.fetch_by_account_id(current_account.id).non_asset_plan? &&
                       privilege?(:manage_agents))
        },
        financial_management: {
          url: '/cmdb/finance',
          privilege: current_account.features_included?(:finance) && ( privilege?(:manage_cost) || privilege?(:configure_financial_management) ),
          name_key: 'new_admin_financial_management'
        },
        contract_type: {
          url: '/cmdb/contract_types',
          privilege: manage_cmdb? && current_account.features_included?(:contract)
        },
        'purchase_order-fields': {
          url: '/admin/purchase_order_fields',
          privilege: has_admin_tasks && current_account.features_included?(:purchase_order)
        },
        requesters: {
          url: '/itil/requesters/filter/all',
          privilege: privilege?(:view_contacts) && !msp_enabled?,
          pjax: true
        },
        contacts: {
          url: '/itil/requesters/filter/all',
          privilege: privilege?(:view_contacts) && msp_enabled?,
          pjax: true
        },
        requesters_import: {
          privilege: has_manage_contacts && !msp_enabled?
        },
        contacts_import: {
          privilege: has_manage_contacts && msp_enabled?
        },
        'user-fields': {
          url: '/admin/user_fields',
          privilege: has_admin_tasks
        },
        cab: {
          url: '/itil/cabs',
          privilege: current_account.features_included?(:itil_modules) && has_admin_tasks
        },
        departments: {
          url: '/itil/departments',
          privilege: privilege?(:view_department) && !msp_enabled?
        },
        'department-fields': {
          url: '/admin/department_fields',
          privilege: has_admin_tasks & !msp_enabled?
        },
        companies: {
          url: '/itil/departments',
          privilege: privilege?(:view_department) && msp_enabled?
        },
        'company-fields': {
          url: '/admin/department_fields',
          privilege: has_admin_tasks & msp_enabled?
        },
        service_catalog: {
          url: resource_locator(:catalog_items, :index),
          privilege: current_account.features_included?(:service_catalog) && (privilege?(:edit_service_catalog))
        },
        add_new_vendor: {
          url: '/itil/vendors/new',
          privilege: privilege?(:manage_configuration_settings)
        },
        add_new_requester: {
          url: '/itil/requesters/new',
          privilege: has_manage_contacts && !msp_enabled?
        },
        blocked_requester: {
          url: '/itil/requesters/filter/blocked',
          privilege: has_manage_contacts && !msp_enabled?
        },
        deleted_requester: {
          url: '/itil/requesters/filter/deleted',
          privilege: has_manage_contacts && !msp_enabled?
        },
        unverified_requester: {
          url: '/itil/requesters/filter/unverified',
          privilege: has_manage_contacts && !msp_enabled?
        },
        verified_requester: {
          url: '/itil/requesters/filter/verified',
          privilege: has_manage_contacts && !msp_enabled?
        },
        add_new_contact: {
          url: '/itil/requesters/new',
          privilege: has_manage_contacts && msp_enabled?
        },
        blocked_contact: {
          url: '/itil/requesters/filter/blocked',
          privilege: has_manage_contacts && msp_enabled?
        },
        deleted_contact: {
          url: '/itil/requesters/filter/deleted',
          privilege: has_manage_contacts && msp_enabled?
        },
        unverified_contact: {
          url: '/itil/requesters/filter/unverified',
          privilege: has_manage_contacts && msp_enabled?
        },
        verified_contact: {
          url: '/itil/requesters/filter/verified',
          privilege: has_manage_contacts && msp_enabled?
        },
        deleted_agent: {
          url: '/agents/filter/deleted',
          privilege: privilege?(:view_agents)
        },
        embedded_widget: {
          url: '/admin/widget_config#embedded'
        },
        color: {
          url: "/admin/portal/#{current_account.main_portal_from_cache.id}/template#preferences",
          privilege: has_admin_tasks
        },
        agent_group: {
          url: resource_locator('agent_groups', :index),
          privilege: has_admin_tasks
        },
        requester_group: {
          url: '/itil/requester_groups',
          privilege: privilege?(:view_contacts) && !msp_enabled?
        },
        contact_group: {
          url: '/itil/requester_groups',
          privilege: privilege?(:view_contacts) && msp_enabled?
        },
        add_requester_group: {
          url: '/itil/requester_groups/new',
          privilege: has_manage_contacts && !msp_enabled?
        },
        add_contact_group: {
          url: '/itil/requester_groups/new',
          privilege: has_manage_contacts && msp_enabled?
        },
        set_businesshour_group: {
          privilege: feature?(:multiple_business_hours) && (has_admin_tasks || privilege?(:manage_business_calendars_and_sla_policies))
        },
        add_new_group: {
          url: '/groups/new',
          privilege: privilege?(:manage_agents)
        },
        requester_portal: {
          privilege: !msp_enabled?
        },
        'canned-response': {
          url: resource_locator('folders', :index),
          privilege: privilege?(:manage_tickets) || true,
          pjax: true
        },
        scenario: {
          url: resource_locator('scenario_automations', :index),
          privilege: feature?(:scenario_automations) && (privilege?(:manage_tickets) || privilege?(:edit_ticket_properties) || privilege?(:manage_scenario_automation_rules))
        },
        form_template: {
          url: resource_locator('admin_form_templates', :index),
          privilege: current_account.features_included?(:form_templates) && (privilege?(:manage_ticket_templates) || privilege?(:manage_change_templates)),
          one_liner_key: (privilege?(:manage_change_templates) && current_account.features_included?(:itil_modules)) ? 'form_template_tickets_changes' : 'form_template_tickets',
        },
        change_lifecycle:  {
          url: resource_locator('admin_change_management_index', :index),
          privilege: privilege?(:manage_change_lifecycle) && current_account.itil_enabled?
        },
        sandbox: {
          url: resource_locator('admin_sandbox_index', :index),
          privilege: (has_admin_tasks || privilege?(:manage_sandbox)) && current_account.show_sandbox? # to be updated after ESM migration
        },
        freshrelease: {
          url: '/admin/freshrelease',
          privilege: has_admin_tasks
        },
        closure_rules: {
          url: '/admin/closure_rules',
          privilege: privilege?(:manage_closure_rules),
          one_liner_key: Account.current.features_included?(:itil_modules) ? 'closure_rules_tickets_problems' : 'closure_rules_tickets',
        },
        business_object:{
          url: url_generator('/a/admin/custom_objects'),
          privilege: privilege?(:manage_dispatch_rules) && current_account.business_object_enabled?,
          ember_route: true
        },
        business_rules: {
          url: url_generator('/admin/business_rules'),
          privilege: current_account.business_rules_enabled? && privilege?(:manage_dispatch_rules)
        },
        orchestration_center: {
          url: '/admin/orchestration_center',
          privilege: (current_account.workflow_apps? || current_account.workflow_orchestration?) && has_admin_tasks
        },
        alert_integrations: {
          url: '/a/admin/itom/alert-integrations',
          privilege: (privilege?(:manage_alerts) || privilege?(:configure_alert_management)) && current_account.alert_management_enabled?, # to be updated after ESM migration
          ember_route: true
        },
        alert_rules: {
          url: '/a/admin/itom/alert-rules',
          privilege: (privilege?(:manage_alerts) || privilege?(:configure_alert_management)) && current_account.alert_management_enabled?, # to be updated after ESM migration
          new_pill_hide: !feature?(:display_alert_intelligence),
          ember_route: true
        },
        on_call_schedules: {
          url: url_generator('/a/admin/itom/oncall-schedules'),
          privilege: privilege?(:view_schedules) && feature?(:oncall_scheduling),
          ember_route: true
        },
        devops_tools:{
          url: url_generator('/a/admin/devops_tools'),
          privilege: has_admin_tasks && current_account.devops_platform_enabled?,
          ember_route: true
        },
        status_page: {
          url: url_generator('/a/admin/status-page'),
          privilege: feature?(:status_page) && privilege?(:manage_status_page_configs),
          ember_route: true
        },
        response_suggestions: {
          url: '/a/admin/response_suggestions',
          privilege: has_admin_tasks && feature?(:predictive_intelligence) && current_account.solution_article_or_canned_enabled?,
          ember_route: true
        },
        collaborate: {
          url: '/a/admin/collaborate',
          privilege: has_admin_tasks,
          ember_route: true
        },
        freshdesk:{
          url: '/admin/freshdesk',
          privilege: has_admin_tasks
        },
        'project-collaboration': {
          url: admin_project_management_collaboration_index_path,
          privilege: current_account.fr_pm_enabled? && privilege?(:manage_all_projects)
        },
        credential:{
          url: url_generator('/admin/credentials'),
          privilege: (has_admin_tasks || privilege?(:manage_credentials))
        },
        data_archival: {
          url: '/a/admin/data-archival',
          privilege: has_admin_tasks,
          ember_route: true
        },
        knowledge_base_settings: {
          url: '/b/admin/knowledge-base',
          privilege: privilege?(:manage_solutions) && current_account.mee_article_lifecycle? && Workspace.current.try(:global_workspace?),
          react_route: true,
          name_key: 'knowledge_base',
        },
        freddy: {
          url: '/a/admin/freddy-features',
          privilege: has_admin_tasks && current_account.freddy_configs_enabled?,
          ember_route: true
        }
      }
    end
  end
  ######### Admin groups & Associated admin items Constant ########

  # New nested layout, without ESM items ! (existing accounts)
  ADMIN_GROUP = {
    "account-settings": %w(account billing rebranding security sandbox day_pass audit_logs email-notifications data_archival),
    "user": %w(agent role departments companies department-fields company-fields contacts requesters user-fields cab agent_group requester_group contact_group work_schedules),
    "freddy_ai": %w(freddy),
    "channels": {
      "email": %w(email_settings_and_mailboxes),
      "chat": %w(freshchat),
      "other_channels": %w(freshdesk_contact_center freshdesk support_portal feedback_widget status_page)
    },
    "service_management": {
      "helpdesk_settings": %w(business-hours sla_ola priority-matrix field-manager form_template business_rules tags survey-settings closure_rules change_lifecycle knowledge_base_settings),
      "service_request_management": %w(service_catalog employee_onboarding employee_offboarding)
    },
    "automation_and_productivity": {
      "automation": %w(workflow supervisor orchestration_center scenario credential),
      "agent_productivity": %w(canned-response schedules response_suggestions gamification-settings email_commands_setting team-huddle collaborate),
      "extensibility": %w(apps business_object)
    },
    "devops_management": %w{devops_tools},
    "configuration": %w(ci_types asset_types cloud_management saas_management discovery_hub product_catalogue vendors vendor-fields application_fields contract_type purchase_order-fields locations financial_management relationship_types),
    "it-operations-management": %w(alert_rules alert_integrations on_call_schedules),
    "project-management": %w(project-fields project-collaboration import-from-jira project-integrations workload_management freshrelease)
  }

  # Sandbox specifics
  SB_ADMIN_GROUP = ADMIN_GROUP.dup
  SB_ADMIN_GROUP[:'account-settings'] = SB_ADMIN_GROUP[:'account-settings'] - %w['account', 'billing']
  SANDBOX_REMOVABLE_LIST = %w[billing account dispatcher observer]

  ######### keywords Constant ########

  ####### Keywords HASH Structure ###################

  #### Each :keyword will used as a key of its i18n content ####

  # :admin_item (sym)       =>    {
  #   :open_keywords        =>    [array of keywords (sym)],
  # In case of spl (URL or Privilege) need to assign, the data will get fetch from @admin_item
  #   :closed_keywords      =>    [array of keywords (sym)]
  # }

  ##################################################
  ADMIN_KEYWORDS = {
    email_settings_and_mailboxes: {
      open_keywords: [:email, :configure_support_email, :Personalized_email_replies, :remove_ticket_id, :reply_to_email],
      closed_keywords: [:multiple_mailboxes, :custom_mailbox]
    },
    feedback_widget: {
      open_keywords: [:customize_feedback_widget, :embedded_widget, :popup_widget]
    },
    rebranding: {
      open_keywords: [:set_time_zone, :set_helpdesk_language, :set_portal_url, :set_ticket_id,
        :set_portal_name, :supported_languages, :portal_customization],
      closed_keywords: [:layout_customization, :stylesheet_customization, :custom_domain_name]
    },
    'customer-fields': {
      open_keywords: [:customize_new_contact_form, :customize_new_company_form]
    },
    agent: {
      open_keywords: [:occasional_agent, :daypass_agent],
      closed_keywords: [:add_new_agent]
    },
    sla_ola: {
      open_keywords: [:configure_escalation_emails],
      closed_keywords: [:create_new_sla, :create_new_ola]
    },
    'business-hours': {
      open_keywords: [:operating_hours, :set_holiday_list, :business_hours_multiple_locations]
    },
    supervisor: {
      open_keywords: [:hourly_trigger]
    },
    'survey-settings': {
      open_keywords: [:customer_survey]
    },
    'gamification-settings': {
      open_keywords: [:gamification]
    },
    integrations: {
      open_keywords: [:list_all_integrations]
    },
    apps: {
      open_keywords: [:integrations, :list_all_apps, :custom_apps, :plugs, :freshplugs]
    },
    account: {
      open_keywords: [:invoice_emails, :export_data],
      closed_keywords: [:cancel_service]
    },
    vendors: {
      closed_keywords: [:add_new_vendor]
    },
    'form-fields': {
      open_keywords: [:custom_fields]
    },
    'field-manager': {
      open_keywords: [:form_fields, :time_entry_fields]
    },
    data_archival: {
      open_keywords: [:archive, :ticket_archival]
    },
    discovery_hub: {
      open_keywords: [:discovery, :probe, :block_list, :scan, :network_scan, 'device_42']
    },
    requesters: {
      closed_keywords: [:requesters_import, :add_new_requester, :blocked_requester, :deleted_requester, :unverified_requester, :verified_requester]
    },
    cab: {
      open_keywords: [:cab]
    },
    security: {
      open_keywords: [:ssl_encryption, :single_signon, :saml, :trusted_ip]
    },
    'customer-portal': {
      open_keywords: [:signin_using_google, :suggestion_solutions, :web_portal],
      closed_keywords: [:requester_portal]
    },
    service_catalog: {
      open_keywords: [:service_item]
    },
    agent_group: {
      closed_keywords: [:automatic_ticket_assignment, :set_businesshour_group, :add_new_group]
    },
    requester_group: {
      closed_keywords: [:requester_group, :add_requester_group]
    },
    contact_group: {
      closed_keywords: [:contact_group, :add_contact_group]
    },
    contacts: {
      closed_keywords: [:contacts_import, :add_new_contact, :blocked_contact, :deleted_contact, :unverified_contact, :verified_contact]
    },
    'user-fields': {
      open_keywords: [:customize_new_user_form, :customize_new_requester_form, :customize_new_contact_form, :"contact-fields", :"requester-fields", :"agent-fields"]
    },
    contract_type: {
      open_keywords: [:customize_contract_types, :customize_contract_forms]
    },
    role: {
      open_keywords: [:agent_roles_permissions],
      closed_keywords: [:add_new_agent_role]
    },
    freshdesk_contact_center: {
      open_keywords: [:caller]
    },
    freshrelease: {
      open_keywords: [],
      closed_keywords: []
    }
  }

  KEYWORDS_META = {
    stylesheet_customization:                   [:css_customization, :customisation],
    custom_domain_name:                         [:cname],
    portal_customization:                       [:rebrand_portal, :customisation],
    automatic_ticket_assignment:                [:round_robin_assignment],
    set_businesshour_group:                     [:multiple_business_hours],
    agent_roles_permissions:                    [:custom_roles],
    single_signon:                              [:sso],
    trusted_ip:                                 [:trusted_ip_meta],
    business_hours_multiple_locations:          [:multiple_business_hours],
    ticket_creation_rules:                      [:automations, :workflows],
    hourly_trigger:                             [:automations, :workflows],
    event_based_rules:                          [:automations, :workflows],
    scenario:                                   [:macros],
    form_template:                              [:template],
    "canned-response":                          [:predefined_responses],
    import:                                     [:zendesk_import],
    day_pass:                                   [:occasional_agent],
    custom_mailbox:                             [:custom_mailbox_meta],
    custom_fields:                              [:problem_fields, :change_fields, :release_fields, :ticket_fields, :ticket_form, :problem_form, :change_form, :release_form, :mandate_field, :additional_fields],
    "email-notifications":                      [:problem_notification, :change_notification, :release_notification, :ticket_notification, :cmdb_notification, :asset_notification, :expiry_notification, :contract_notification, :task_notification],
    email_commands_setting:                     [:network_monitoring, :alert_incident],
    list_all_integrations:                      [:project_management, :bug_tracking, :time_tracking, :desktop_sharing, :remote_sharing],
    customer_survey:                            [:feedback],
    schedules:                                  [:task_schdule, :preventive_maintenance],
    ci_types:                                   [:ci_type, :asset_type],
    asset_types:                                [:ci_type],
    discovery:                                  [:ip_range, :user_import, :proxy, :windows, :wmi, :active_dir, :ad, :device_scan],
    financial_management:                       [:depreciation, :manage_cost],
    requesters:                                 [:user, :requesters, :send_activation_mail],
    requesters_import:                          [:user_import, :csv_import, :google_import, :user_export],
    departments:                                [:customer, :user, :requesters],
    companies:                                  [:customer, :user, :contacts],
    security:                                   [:authondication, :sso, :remote, :restricted_list, :custom_ssl],
    billing:                                    [:choose_plan, :credit_card, :buy, :plan_upgrade, :subscribe, :purchase, :renewal, :activate, :choose_plan, :pay, :trial, :unsubscribe, :payment, :estate, :garden, :blossom, :sprout, :peyments, :buy_assets],
    cab:                                        [:change_approvals, :change_advisory],
    layout_customization:                       [:portal_customization, :portal_pages, :layout_pages],
    email:                                      [:include_to],
    employee_onboarding:                        [:new_hire],
    employee_offboarding:                       [:offboarding, :termination, :resignation],
    response_suggestions:                       [:canned_responses, :solution_article, :freddy, :similar_incidents],
    freddy:                                     [:conversational_support, :conversational_insights, :similar_incident_suggester, :solution_article_generator, :writing_assistant, :summary_generator, :reply_suggester, :freddy_for_quick_actions, :ticket_field_suggester, :alert_grouping]
  }

  ######### Constructing Admin Page ########
  def add_additional_class(item)
    if item.eql?('sandbox') and current_account.ws_sandbox?
      'sandbox-active'
    end
  end

  def add_span_class(admin_item)
    admin_item[:new_pill_hide] ? 'new-pill-hide' : ''
  end

  def admin_link(items)
    link_item =
      items.map do |item|
        # esm clean up
        admin_item = admin_items[item.to_sym]
        next if admin_item[:local_module]
        next if !admin_item[:privilege] || (current_account.is_sandbox? && SANDBOX_REMOVABLE_LIST.include?(item))   ## Skip according to the item privilege
        next if item.eql?('freshrelease') && ( current_account.features_included?(:fr_project) || !current_account.features_included?(:freshrelease) ) # don't render fr if newgen project
        expiry_in = [(current_account.get_sandbox_expiry_date.to_date - Time.zone.today).to_i, 0].max if item.eql?('sandbox') && current_account.ws_sandbox? && current_account.get_sandbox_expiry_date.present?
        if add_additional_class(item).eql?('sandbox-active') && expiry_in.present? && expiry_in <= 30
          link_content = <<-HTML
            <div class="img-outer"><i class = "admin-icon-#{ item.to_s }" ></i></div>
            <div class="admin-icon-text #{item.to_s} sandbox-expiry"><span>#{t(".#{item.to_s}")}</span><span class="ficon-show-activities expiriy-icon">#{I18n.t('date.days_generic', number: expiry_in)}</span><div class="sub-text">#{t(".one_liner_info.#{item.to_s}")}</div></div>
          HTML
        else
          link_content = <<-HTML
            <div class="img-outer"><i class = "admin-icon-#{item.to_s}" ></i></div>
            <div class="admin-icon-text #{item.to_s} #{add_additional_class(item)}"><span class="#{add_span_class(admin_item)}">#{admin_item[:name_key] ? t(".#{admin_item[:name_key]}") : t(".#{item.to_s}")}</span><div class="sub-text">#{admin_item[:one_liner_key] ? t(".one_liner_info.#{admin_item[:one_liner_key]}") : t(".one_liner_info.#{item.to_s}")}</div></div>
          HTML
        end

        if admin_item[:react_route]
          route = React::Constants::ROUTES[item.to_sym]
          content_tag( :li, pjax_link_to(link_content.html_safe, admin_item[:url].html_safe, {}, nil, route))
        elsif admin_item[:pjax] || admin_item[:ember_route]
          route = Ember::Constants::ROUTES[item.to_sym]
          content_tag( :li, pjax_link_to(link_content.html_safe, admin_item[:url].html_safe, {}, route))
        else
          content_tag( :li, link_to(link_content.html_safe, admin_item[:url].html_safe))
        end
      end
    link_item.join.html_safe
  end

  def build_admin_prefpane
    cmdb_enabled = current_account.ham_enabled?
    non_asset_plan = Subscription.fetch_by_account_id(current_account.id).non_asset_plan?

    admin_html = Admin::HomeHelperNonEsmExisting::ADMIN_GROUP.map do |group_title, items|
      next if !cmdb_enabled && group_title.eql?(:configuration)

      # nested child, level1, level2 and level3 combination
      if items.kind_of?(Hash)
        li_items = items.each_with_object(''.dup) do |key, values|
          url = get_link_items(key.second, non_asset_plan, group_title)
          next if url.blank?
          values << content_tag(:div,
            content_tag(:h2, "<span>#{ t('.' + admin_group_value(key.first)) }</span>".html_safe, class: 'title') +
            content_tag(:ul, url, class: 'admin_icons').html_safe, class: 'sub-section' )
        end
        next if li_items.blank?
      else # level1 and level2 combination
        url = get_link_items(items, non_asset_plan, group_title)
        next if url.blank?
      end

      # Dynamic title switching based on feature
      group_title = 'project_and_workload_management' if group_title.eql?(:'project-management') && workload_management_admin?
      li_content = li_items.present? ? li_items.html_safe : content_tag(:ul, url, class: 'admin_icons').html_safe

      content_tag(:div,
        content_tag(:h3, "<span>#{ t('.' + admin_group_value(group_title)) }</span>".html_safe, class: 'title') +
        content_tag(:p, "#{ t('.' + 'new_admin_' + group_title.to_s + '_description') }") +
        li_content, class: "admin #{ cycle('odd', 'even') } #{group_title} ")
    end

    admin_html.join.html_safe
  end

  def get_link_items(items, non_asset_plan, group_title)
    if non_asset_plan && (group_title.eql?(:configuration) || group_title.eql?(:user))
      group_title.eql?(:configuration) ? admin_link(items - %w[locations discovery_hub]) : admin_link(items + ['locations'])
    else
      admin_link(items)
    end
  end

  def manage_cmdb?
    current_account.ham_enabled? && privilege?(:manage_configuration_settings)
  end

  def admin_group_value(group_title)
    group_title.eql?(:configuration) ? ci_type_to_asset_type(group_title.to_s) : group_title.to_s
  end

  ###########################################

  ###### Generating Admin UI Keywords #######

  def generate_keywords_hash
    keywords_hash = Hash.new
    admin_group = current_account.is_sandbox? ? SB_ADMIN_GROUP : ADMIN_GROUP
    admin_group.each do |_group_name, items|
      if items.kind_of?(Hash) # Nested levels - channels | service_management | automation_and_productivity
        items.each do |_sub_key, subitems| # email, chat, other_channels | helpdesk_settings, service_request_management | automation, agent_productivity, extensibility
          keywords_hash.merge!(keywords(subitems))
        end
      else
        keywords_hash.merge!(keywords(items))
      end
    end
    keywords_hash
  end

  def keywords(admin_items_array)
    kw_items = Hash.new
    # is_local_ws  = !Workspace.current.try(:global_workspace?)
    admin_items_array.each do |item|
      ## Skip according to the item privilege
      next unless admin_items[item.to_sym][:privilege]
      ## Item URL
      url = admin_items[item.to_sym][:url]
      meta = KEYWORDS_META[item.to_sym]

      ## `:name_key` value also has to get included for search
      admin_item = admin_items[item.to_sym]
      _key = admin_item[:name_key] ? t(".#{admin_item[:name_key]}") : t(".#{item.to_s}")

      kw_items[_key] = [url, "admin-icon-#{item}"].concat(meta.blank? ? [] : [meta.map { |e| t("admin.home.keywords.#{e}") }])

      ## if item has keywords
      if( (kw_item = ADMIN_KEYWORDS[item.to_sym]).present? )
        # Collecting open items
        (kw_item[:open_keywords] || []).each do |kw|
          kw_items.merge!(collect_keywords(kw, url, item))
        end

        # Collecting privilege based meta items
        (kw_item[:closed_keywords] || []).each do |kw|
          kw_items.merge!(collect_keywords(kw,
            (admin_items[kw][:url] || url), item)) if admin_items[kw][:privilege].nil? || admin_items[kw][:privilege]
        end
      end

    end
    kw_items
  end

  def collect_keywords(keyword, url, item)
    meta = KEYWORDS_META[keyword.to_sym]
    item_value = [url, "admin-icon-#{item}"]
    item_value << (meta || []).map { |e| t("admin.home.keywords.#{e}") }

    Hash[t("admin.home.keywords.#{keyword}"), item_value]
  end

  def get_gallery_url
    (current_account.freshid_org_v2_enabled? && '/a/admin/marketplace/gallery?route=home') || '/integrations/applications'
  end
  ############################################

  private

  def workload_management_admin?
    current_account.workload_management? && (current_user.is_account_admin? || current_user.privilege?(:admin_tasks))
  end
end
