# frozen_string_literal: true

# New nested layout with new grid items in new ui (Currently new account only)
module Admin
  module ItsmHomeHelper
    include Admin::CommonHomeHelper

    ######### Admin Items ########
    def admin_items
      has_journeys_feature = current_account.journeys_enabled?
      is_esm_cloud = current_account.esm_cloud_type?
      @admin_items ||= begin
        {
          manage_workspace: {
            url: '/a/admin/workspaces',
            privilege: !msp_enabled? && !multi_account_msp_enabled? && can_manage_ws_account_level?,                                      # currently not applicable in MSP mode
            one_liner_key: 'manage_workspace_settings',
            visible: VISIBILITY[:global_only]
          },
          manage_entities: {
            url: '/b/admin/entities',
            privilege: current_account.multi_entity_ui?,
            one_liner_key: 'manage_entities_settings',
            visible: VISIBILITY[:global_only]
          },
          workspace_settings: {
            url: '/a/admin/workspaces/' + current_ws_id.to_s + '/edit',
            privilege: !msp_enabled? && !single_workspace? && (can_manage_ws? || can_view_agents?),                  # currently not applicable in MSP mode
            one_liner_key: 'manage_workspace',
            visible: VISIBILITY[:local_only]
          },
          email_settings_and_mailboxes: {
            url: resource_locator('admin_email_configs', :index),
            privilege: manage_email_settings_privilege?,
            visible: VISIBILITY[:local_only],
            one_liner_key: 'email_settings_and_mailboxes_v2'
          },
          freshdesk_contact_center: {
            url: '/admin/phone',
            privilege: admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          support_portal: {
            url: current_account.mee_multiple_portals_erm? ? url_generator('/a/admin/portals') : itil_multiple_portals_path,
            privilege: admin_tasks_privilege?,
            name_key: (msp_enabled? || current_account.multiple_portals_feature_enabled?) ? 'multi-portals' : 'portal',
            one_liner_key: support_portal_one_liner_key,
            visible: VISIBILITY[:global_only]
          },
          feedback_widget: {
            url: admin_widget_config_index_path,
            privilege: admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          freshchat: {
            url: '/admin/chat',
            privilege: admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          rebranding: {
            url: rebranding_page,
            privilege: admin_tasks_privilege? && !current_account.mee_multiple_portals_erm?,
            visible: VISIBILITY[:global_only]
          },
          sd_settings: {
            url: (current_account.esm_multiple_portals_itsm? && !current_account.features_included?(:msp_plugin)) ? '/b/admin/servicedesk-settings' : '/admin/servicedesk-settings',
            privilege: admin_tasks_privilege? && (current_account.mee_multiple_portals_erm? || (current_account.esm_multiple_portals_itsm? && !current_account.features_included?(:msp_plugin))),
            visible: VISIBILITY[:global_only]
          },
          'customer-fields': {
            url: '/admin/user_fields',
            privilege: admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          'customer-portal': {
            url: '/admin/portal',
            privilege: admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          agent: {
            url: '/agents',
            privilege: current_user.user_workspaces(:view_agents).present?,
            pjax: true,
            visible: VISIBILITY[:global_only]
          },
          role: {
            url: Account.current.er_granular_rbac? ? '/b/admin/roles' : '/a/admin/roles',
            privilege: feature?(:custom_roles) && current_user.user_workspaces(:view_roles).present?,
            visible: VISIBILITY[:global_only]
          },
          security: {
            url: '/admin/security',
            privilege: admin_tasks_privilege? && !current_account.mee_multiple_portals_erm?,
            visible: VISIBILITY[:global_only]
          },
          sla_ola: {
            url: resource_locator('sla_policies', :index),
            privilege: privilege?(:manage_business_calendars_and_sla_policies) && !current_account.itsm_policy_grouping?,
            new_pill_hide: false
          },
          xla_policies: {
            url: url_generator('/admin/policies-rules/xla-policies', react_route: true),
            # Todo: needs to add privilege check for xla policies
            privilege: current_account.itsm_ticket_xla_policy? && !current_account.itsm_policy_grouping?,
            react_route: true
          },
          'business-hours': {
            url: resource_locator('admin_business_calendars', :index),
            privilege: feature?(:business_hours) && privilege?(:manage_business_calendars_and_sla_policies) && !current_account.itsm_policy_grouping?
          },
          tags: {
            url: resource_locator('tags', :index),
            privilege: privilege?(:manage_fields_and_tags),
            visible: VISIBILITY[:local_only]
          },
          supervisor: {
            url: resource_locator('admin_supervisor_rules', :index),
            privilege: privilege?(:manage_supervisor_rules) && !current_account.itsm_policy_grouping?,
            name_key: 'new_admin_supervisor'
          },
          'survey-settings': {
            url: url_generator('/admin/surveys'),
            privilege: current_account.features_included?(:surveys) && privilege?(:manage_customer_satisfaction_surveys) && !current_account.csat_survey_serv?,
            name_key: 'new_admin_survey-settings'
          },
          'freshsurvey-settings': {
            url: url_generator('/a/admin/surveys'),
            privilege: csat_survey_serv?,
            name_key: 'new_admin_freshsuvey_settings',
            ember_route: true
          },
          email_commands_setting: {
            url: '/admin/email_commands_settings',
            privilege: privilege?(:manage_email_settings),
            visible: VISIBILITY[:global_only]
          },
          'gamification-settings': {
            url: resource_locator('admin_gamification_index', :index),
            privilege: current_account.features_included?(:gamification) && (admin_tasks_privilege? || privilege?(:configure_gamification)),
            name_key: 'new_admin_gamification-settings',
          },
          apps: {
            url: get_gallery_url,
            privilege: helpdesk_agent?,
            visible: (admin_tasks_privilege? || can_manage_ws?) ? VISIBILITY[:global_only] : VISIBILITY[:global_and_local]
          },
          connector_apps: {
            url: '/a/admin/connector-apps',
            privilege: current_account.features_included?(:connector_apps) && helpdesk_agent?,
            visible: (admin_tasks_privilege? || can_manage_ws?) ? VISIBILITY[:global_only] : VISIBILITY[:global_and_local]
          },
          account: {
            url: '/account',
            privilege: privilege?(:manage_account),
            visible: VISIBILITY[:global_only]
          },
          billing: {
            url: current_account.subscription_url,
            privilege: privilege?(:manage_account),
            visible: VISIBILITY[:global_only]
          },
          multiple_mailboxes: {
            privilege: feature?(:multiple_emails)
          },
          layout_customization: {
            url: "/admin/portal/#{current_account.main_portal_from_cache.id}/template#layout",
            privilege:feature?(:layout_customization)
          },
          stylesheet_customization: {
            url: "/admin/portal/#{current_account.main_portal_from_cache.id}/template#custom_css",
            privilege: feature?(:css_customization)
          },
          custom_domain_name: {
            privilege: admin_tasks_privilege?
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
            url: 'a/admin/roles/new',
            visible: VISIBILITY[:global_only]
          },
          trusted_ip: {
            privilege: current_account.features_included?(:whitelisted_ips)
          },
          custom_mailbox: {
            privilege: current_account.features_included?(:mailbox)
          },
          'day_pass': {
            url: day_pass_url,
            privilege: privilege?(:manage_account) && (!current_account.subscription_from_cache.sprout?),
            visible: VISIBILITY[:global_only]
            # Day passes should not be available for sprout. Inorder to avoid queries to subscriptions and subscription_plans tables, we have the feature check
          },
          'email-notifications': {
            url: resource_locator('email_notifications', :index),
            privilege: privilege?(:manage_email_settings)
          },
          'priority-matrix': {
            url: resource_locator('admin_priority_matrices', :index),
            privilege: Workspace.current.features_included?(:priority_matrix) && privilege?(:manage_dispatch_rules), # to be updated after ESM migration
            visible: VISIBILITY[:local_only]
          },
          'team-huddle': {
            url: '/admin/team_huddle',
            privilege: !Account.current.deprecated_team_huddle? && (!PodConfig['CURRENT_POD'].eql?('podapsouth1') && !Subscription.fetch_by_account_id(current_account.id).sprout? && admin_tasks_privilege?) && !::Account.current.esm_cloud_type?,
            visible: VISIBILITY[:global_only]
          },
          'field-manager': {
            url: (is_esm_cloud && !global_workspace? && !single_workspace?) ? resource_locator('form_fields', :index,  module_name: 'ticket') : resource_locator('field_templates', :index),
            privilege: privilege?(:manage_fields_and_tags),
            pjax: true
          },
          'schedules': {
            url: resource_locator('schedules', :index),
            privilege: current_account.features_included?(:scheduler) && privilege?(:schedule_tickets),
            visible: VISIBILITY[:local_only]
          },
          workflow: {
            url: resource_locator('admin_automators', :index),
            privilege: (privilege?(:manage_dispatch_rules) || privilege?(:manage_alert_workflows)) && Account.current.workflow_feature_enabled?,
            visible: privilege?(:manage_dispatch_rules) ? VISIBILITY[:global_and_local] : VISIBILITY[:local_only]
          },
          audit_logs: {
            url: resource_locator('admin_layout_audit_logs', :index),
            privilege: privilege?(:manage_audit_logs) && current_account.features_included?(:audit_log),
            local_one_liner_key: 'audit_logs_local'
          },
          employee_onboarding: {
            url: '/admin/employee_onboarding',
            privilege: admin_tasks_privilege? && current_account.features_included?(:employee_onboarding),
            visible: VISIBILITY[:global_only]
          },
          employee_offboarding: {
            url: '/admin/employee_offboarding',
            privilege: admin_tasks_privilege? && current_account.features_included?(:offboarding),
            visible: VISIBILITY[:global_only]
          },
          employee_journeys: {
            url: '/b/admin/journey-configs',
            privilege: has_journeys_feature && current_user.user_workspaces(:view_journeys).present?,
            visible: VISIBILITY[:global_only]
          },
          'product_catalogue': {
            url: '/itil/products',
            privilege: manage_cmdb?,
            visible: VISIBILITY[:global_only]
          },
          'vendors': {
            url: '/itil/vendors',
            privilege: manage_cmdb?,
            visible: VISIBILITY[:global_only]
          },
          'vendor-fields': {
            url: '/admin/vendor_fields',
            privilege: manage_cmdb?,
            visible: VISIBILITY[:global_only]
          },
          'project-fields': {
            privilege: current_account.fr_pm_enabled? && privilege?(:manage_all_projects),
            ember_route: true,
            url: '/a/admin/project-management/admin-settings/project-form',
            visible: VISIBILITY[:global_only]
          },
          'project-integrations': {
            privilege: !current_account.esm_cloud_type? && current_account.fr_pm_enabled? && privilege?(:manage_all_projects),
            ember_route: true,
            url: '/a/admin/project-management/admin-settings/integrations',
            visible: VISIBILITY[:global_only]
          },
          'import-from-jira': {
            privilege: current_account.fr_pm_enabled? && privilege?(:manage_all_projects),
            ember_route: true,
            url: '/a/admin/project-management/admin-settings/jira-import',
            visible: VISIBILITY[:global_only]
          },
          workload_management: {
            privilege: workload_management_admin?,
            ember_route: true,
            url: '/a/admin/workload-management',
            visible: VISIBILITY[:global_only]
          },
          work_schedules: {
            privilege: manage_work_schedule?,
            ember_route: true,
            url: '/a/admin/work-schedules',
            visible: VISIBILITY[:global_only]
          },
          application_fields: {
            url: '/admin/application_fields',
            privilege: manage_cmdb?,
            visible: VISIBILITY[:global_only]
          },
          saas_management: {
            url: '/admin/saas_management',
            privilege: admin_tasks_privilege? && SubscriptionPlan::SAAS_MANAGEMENT_PLANS.key?(current_account.subscription.plan_id),
            visible: VISIBILITY[:global_only]
          },
          cloud_management: {
            privilege: admin_tasks_privilege? && manage_cmdb?,
            ember_route: true,
            url: '/a/admin/cloud-management',
            visible: VISIBILITY[:global_only]
          },
          discovery_hub: {
            privilege: admin_tasks_privilege? && manage_cmdb?,
            ember_route: true,
            url: '/a/admin/discovery-hub',
            visible: VISIBILITY[:global_only]
          },
          'relationship_types': {
            url: '/cmdb/relationship_types',
            privilege: manage_cmdb?,
            visible: VISIBILITY[:global_only]
          },
          'ci_types': {
            url: '/cmdb/ci_types',
            privilege: manage_cmdb? && !is_assets_enabled?,
            visible: VISIBILITY[:global_only]
          },
          'asset_types': {
            url: '/cmdb/ci_types',
            privilege: manage_cmdb? && is_assets_enabled?,
            visible: VISIBILITY[:global_only]
          },
          'locations': {
            url: '/cmdb/locations',
            privilege: privilege?(:view_locations),
            visible: VISIBILITY[:global_only]
          },
          'financial_management': {
            url: '/cmdb/finance',
            privilege: current_account.features_included?(:finance) && (privilege?(:manage_cost) || privilege?(:configure_financial_management)),
            name_key: 'new_admin_financial_management',
            visible: VISIBILITY[:global_only]
          },
          'contract_type': {
            url: '/cmdb/contract_types',
            privilege: manage_cmdb? && current_account.features_included?(:contract),
            visible: VISIBILITY[:global_only],
            one_liner_key: itam_powered_from_d42? ? 'contract_type_d42' : 'contract_type'
          },
          "purchase_order-fields": {
            url: '/admin/purchase_order_fields',
            privilege: admin_tasks_privilege? && current_account.features_included?(:purchase_order),
            visible: VISIBILITY[:global_only],
            one_liner_key: itam_powered_from_d42? ? 'purchase_order_fields_d42' : 'purchase_order-fields'
          },
          'requesters': {
            url: '/itil/requesters/filter/all',
            privilege: current_user.user_workspaces(:view_contacts).present? && !msp_enabled?,
            pjax: true,
            visible: VISIBILITY[:global_only]
          },
          'contacts': {
            url: '/itil/requesters/filter/all',
            privilege: current_user.user_workspaces(:view_contacts).present? && msp_enabled?,
            pjax: true,
            visible: VISIBILITY[:global_only]
          },
          'requesters_import': {
            privilege: manage_contacts_privilege? && !msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          'contacts_import': {
            privilege: manage_contacts_privilege? && msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          'user-fields': {
            url: '/admin/user_fields',
            privilege: admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          'cab': {
            url: '/itil/cabs',
            privilege: Workspace.current.itil_enabled? && admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          'departments': {
            url: '/itil/departments',
            privilege: current_user.user_workspaces(:view_department).present? && !msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          'department-fields': {
            url: '/admin/department_fields',
            privilege: admin_tasks_privilege? & !msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          'companies': {
            url: '/itil/departments',
            privilege: current_user.user_workspaces(:view_department).present? && msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          'company-fields': {
            url: '/admin/department_fields',
            privilege: admin_tasks_privilege? & msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          service_catalog: {
            url: service_catalog_url,
            privilege: local_workspace? && service_catalog_privilege?,
            visible: VISIBILITY[:local_only]
          },
          service_catalog_admin: {
            url: service_catalog_url,
            privilege: global_workspace? && service_catalog_privilege?,
            visible: VISIBILITY[:global_only]
          },
          document_templates: {
            url: url_generator('/a/admin/document-templates'),
            privilege: current_account.features_included?(:service_catalog) && privilege?(:edit_service_catalog),
            visible: VISIBILITY[:local_only]
          },
          add_new_vendor: {
            url: '/itil/vendors/new',
            privilege: privilege?(:manage_configuration_settings),
            visible: VISIBILITY[:global_only]
          },
          add_new_requester: {
            url: '/itil/requesters/new',
            privilege: manage_contacts_privilege? && !msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          blocked_requester: {
            url: '/itil/requesters/filter/blocked',
            privilege: manage_contacts_privilege? && !msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          deleted_requester: {
            url: '/itil/requesters/filter/deleted',
            privilege: manage_contacts_privilege? && !msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          unverified_requester: {
            url: '/itil/requesters/filter/unverified',
            privilege: manage_contacts_privilege? && !msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          verified_requester: {
            url: '/itil/requesters/filter/verified',
            privilege: manage_contacts_privilege? && !msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          add_new_contact: {
            url: '/itil/requesters/new',
            privilege: manage_contacts_privilege? && msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          blocked_contact: {
            url: '/itil/requesters/filter/blocked',
            privilege: manage_contacts_privilege? && msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          deleted_contact: {
            url: '/itil/requesters/filter/deleted',
            privilege: manage_contacts_privilege? && msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          unverified_contact: {
            url: '/itil/requesters/filter/unverified',
            privilege: manage_contacts_privilege? && msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          verified_contact: {
            url: '/itil/requesters/filter/verified',
            privilege: manage_contacts_privilege? && msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          deleted_agent: {
            url: '/agents/filter/deleted',
            privilege: current_user.user_workspaces(:view_agents).present?,
            visible: VISIBILITY[:global_only]
          },
          embedded_widget: {
            url: '/admin/widget_config#embedded',
            visible: VISIBILITY[:global_only]
          },
          color: {
            url: "/admin/portal/#{current_account.main_portal_from_cache.id}/template#preferences",
            privilege: admin_tasks_privilege?
          },
          agent_group: {
            url: resource_locator('agent_groups', :index),
            privilege: privilege?(:view_agents),
            visible: VISIBILITY[:local_only]
          },
          requester_group: {
            url: url_generator('/admin/requester_groups'),
            privilege: current_user.user_workspaces(:view_contacts).present? && !msp_enabled?,
            local_module: !single_workspace? && local_workspace?
          },
          contact_group: {
            url: url_generator('/admin/requester_groups'),
            privilege: current_user.user_workspaces(:view_contacts).present? && msp_enabled?,
            local_module: !single_workspace? && local_workspace?
          },
          add_requester_group: {
            url: url_generator('/admin/requester_groups/new'),
            privilege: manage_contacts_privilege? && !msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          add_contact_group: {
            url: url_generator('/admin/requester_groups/new'),
            privilege: manage_contacts_privilege? && msp_enabled?,
            visible: VISIBILITY[:global_only]
          },
          set_businesshour_group: {
            privilege: feature?(:multiple_business_hours) && privilege?(:manage_business_calendars_and_sla_policies)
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
            privilege: privilege?(:manage_tickets) || privilege?(:manage_canned_responses),
            pjax: true,
            visible: VISIBILITY[:local_only]
          },
          scenario: {
            url: resource_locator('scenario_automations', :index),
            privilege: feature?(:scenario_automations) && (privilege?(:edit_ticket_properties) || privilege?(:manage_scenario_automation_rules)),
            visible: VISIBILITY[:local_only]
          },
          form_template: {
            url: resource_locator('admin_form_templates', :index),
            privilege: current_account.features_included?(:form_templates) && (privilege?(:manage_ticket_templates) || privilege?(:manage_change_templates)),
            one_liner_key: (privilege?(:manage_change_templates) && Workspace.current.itil_enabled?) ? 'form_template_tickets_changes' : 'form_template_tickets',
            visible: VISIBILITY[:local_only]
          },
          change_lifecycle: {
            url: resource_locator('admin_change_management_index', :index),
            privilege: privilege?(:manage_change_lifecycle) && Workspace.current.itil_enabled? && !business_agent?,
            visible: VISIBILITY[:local_only]
          },
          change_risk_policy: {
            url: url_generator('/admin/change-risk-policies', react_route: true),
            privilege: Account.current.itsm_change_risk_mgmt? && can_view_change_risk_policy? && Workspace.current.itil_enabled? && !business_agent?,
            react_route: true,
            visible: VISIBILITY[:global_and_local]
          },
          instance_management: {
            url: url_generator('/a/admin/sandbox'),
            privilege: (admin_tasks_privilege? || privilege?(:manage_account) || can_manage_agents? || can_manage_ws?) &&
                        Account.current.instance_management_enabled? && Account.current.can_show_im?
          },
          sandbox: {
            url: resource_locator('admin_sandbox_index', :index),
            privilege: (admin_tasks_privilege? || privilege?(:manage_sandbox)) && current_account.show_sandbox? && !business_agent? && Account.current.esm_sandbox? && !Account.current.can_show_im?
          },
          freshrelease: {
            url: '/admin/freshrelease',
            privilege: admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          closure_rules: {
            url: resource_locator('admin_layout_closure_rules', :index),
            privilege: privilege?(:manage_closure_rules) && !current_account.itsm_policy_grouping?,
            one_liner_key: Workspace.current.itil_enabled? ? 'closure_rules_tickets_problems' : 'closure_rules_tickets',
            visible: VISIBILITY[:local_only]
          },
          business_object:{
            url: url_generator('/a/admin/custom_objects'),
            privilege: privilege?(:manage_dispatch_rules) && current_account.business_object_enabled?,
            ember_route: true,
            visible: Account.current.old_sandbox? ? VISIBILITY[:local_only] : VISIBILITY[:global_and_local]
          },
          business_rules: {
            url: url_generator('/admin/business_rules'),
            privilege: current_account.business_rules_enabled? && privilege?(:manage_dispatch_rules) && !current_account.itsm_policy_grouping?
          },
          orchestration_center: {
            url: '/admin/orchestration_center',
            privilege: (current_account.workflow_apps? || current_account.workflow_orchestration?) && admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          alert_integrations: {
            url: url_generator('/a/admin/itom/alert-integrations'),
            privilege: privilege?(:configure_alert_management) && current_account.alert_management_enabled? && Workspace.current.features_included?(:alert_management),
            ember_route: true,
            visible: VISIBILITY[:local_only]
          },
          alert_rules: {
            url: url_generator('/a/admin/itom/alert-rules'),
            privilege: privilege?(:configure_alert_management) && current_account.alert_management_enabled? && Workspace.current.features_included?(:alert_management) && !(current_account.alert_automator? && !current_account.alert_rules_migration?),
            new_pill_hide: !feature?(:display_alert_intelligence),
            ember_route: true,
            visible: VISIBILITY[:local_only]
          },
          alert_grouping: {
            url: url_generator('/a/admin/itom/alert-grouping'),
            privilege: privilege?(:configure_alert_management) && feature?(:display_alert_intelligence) && current_account.alert_management_enabled? && Workspace.current.features_included?(:alert_management) && current_account.alert_automator? && !current_account.alert_rules_migration?,
            ember_route: true,
            visible: VISIBILITY[:local_only]
          },
          on_call_schedules: {
            url: url_generator('/a/admin/itom/oncall-schedules'),
            privilege: privilege?(:view_schedules) && Workspace.current.features_included?(:oncall_scheduling) && !business_agent?,
            ember_route: true,
            visible: VISIBILITY[:local_only]
          },
          manage_post_incident_reports: {
            url: url_generator('/a/admin/post-incident-reports/manage/templates'),
            privilege: feature?(:major_incident) && Workspace.current.non_global_it_like_template? && privilege?(:manage_pir_templates),
            ember_route: true,
            visible: VISIBILITY[:local_only]
          },
          alert_custom_fields: {
            url: url_generator('/admin/itom/alert-field-manager', react_route: true),
            privilege: privilege?(:configure_alert_management) && current_account.alert_management_enabled? && Workspace.current.features_included?(:alert_management) && current_account.itom_alert_custom_fields?,
            react_route: true,
            visible: VISIBILITY[:global_and_local]
          },
          service_health_status: {
            url: url_generator('/admin/itom/service-health-status', react_route: true),
            privilege: itam_powered_from_d42? && current_account.itom_shm_default_status? &&
              privilege?(:configure_service_health) && Workspace.current.non_global_it_like_template?,
            react_route: true,
            visible: VISIBILITY[:local_only]
          },
          devops_tools: {
            url: url_generator('/a/admin/devops_tools'),
            privilege: admin_tasks_privilege? && current_account.devops_platform_enabled?,
            ember_route: true,
            visible: VISIBILITY[:global_only]
          },
          status_page: {
            url: url_generator('/admin/status-pages', react_route: true),
            privilege: privilege?(:manage_status_page_configs) && Workspace.current.features_included?(:status_page),
            name_key: 'status_pages',
            ember_route: false,
            react_route: true,
            visible: VISIBILITY[:local_only]
          },
          collaborate: {
            url: '/a/admin/collaborate',
            privilege: admin_tasks_privilege?,
            ember_route: true,
            visible: VISIBILITY[:global_only]
          },
          freshdesk:{
            url: '/admin/freshdesk',
            privilege: admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          "project-collaboration": {
            url: admin_project_management_collaboration_index_path,
            privilege: current_account.fr_pm_enabled? && privilege?(:manage_all_projects),
            visible: VISIBILITY[:global_only]
          },
          credential:{
            url: url_generator('/admin/credentials'),
            privilege: privilege?(:manage_credentials)
          },
          account_mode: {
            url: '/a/admin/account-mode',
            privilege: privilege?(:manage_account) && can_switch_account_mode?,
            one_liner_key: 'switch_account_mode',
            visible: VISIBILITY[:global_only]
          },
          data_archival: {
            url: '/a/admin/data-archival',
            privilege: admin_tasks_privilege?,
            ember_route: true,
            visible: VISIBILITY[:global_only]
          },
          knowledge_base_settings: {
            url: '/b/admin/knowledge-base',
            privilege: privilege?(:manage_solutions) && current_account.mee_article_lifecycle?,
            react_route: true,
            name_key: 'knowledge_base',
            visible: VISIBILITY[:global_only]
          },
          data_usage: {
            url: '/a/admin/data-usage',
            privilege: admin_tasks_privilege? && current_account.app_data_usage?,
            ember_route: true,
            visible: VISIBILITY[:global_only]
          },
          freddy: {
            url: '/a/admin/freddy-features',
            privilege: freddy_features?,
            ember_route: true,
            visible: VISIBILITY[:global_only]
          },
          servicebot_msteams: {
            url: '/a/admin/msteams',
            privilege: admin_tasks_privilege?,
            ember_route: true,
            visible: VISIBILITY[:global_only]
          },
          servicebot_slack: {
            url: '/a/admin/slack',
            privilege: admin_tasks_privilege?,
            ember_route: true,
            visible: VISIBILITY[:global_only]
          },
          servicebot_gchat: {
            url: '/a/admin/gchat',
            privilege: admin_tasks_privilege? && current_account.gchat_conversational_va_exai_enabled?,
            ember_route: true,
            visible: VISIBILITY[:global_only]
          },
          policies_rules: {
            url: url_generator('/a/admin/policies-rules'),
            privilege: can_view_policies_rules? && current_account.itsm_policy_grouping?,
            ember_route: true,
          },
          ticket_assignment_policies: {
            url: url_generator('/a/admin/policies-rules/ticket-assignment-policy'),
            privilege: can_view_assignment_policies? && feature?(:route_iq) && !current_account.itsm_policy_grouping?,
            ember_route: true,
            visible: VISIBILITY[:local_only]
          },
          checklist_templates: {
            url: url_generator('/admin/checklist/list', react_route: true),
            privilege: current_account.checklist_enabled? && privilege?(:view_checklist_template),
            react_route: true,
            visible: VISIBILITY[:local_only]
          },
          skillset_management: {
            url: url_generator('/admin/skill-sets', react_route: true),
            privilege: current_account.freddy_skillsets_enabled? && current_account.subscription.enterprise_plan?,
            react_route: true,
            visible: VISIBILITY[:local_only]
          }
        }.tap do |items|
          items.merge!(d42_items) if itam_powered_from_d42?
        end
      end
    end

    def d42_items
      {
        ad_user_sync: {
          url: '/itil/probes_ui',
          privilege: manage_cmdb? && advanced_itam_ad_user_sync?,
          visible: VISIBILITY[:global_only]
        },
        cloud_accounts: {
          url: '/itam/core/cloudinfrastructure',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        device_ignore_rules: {
          url: '/itam/core/deviceignorerule',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        discovery_exclusion_rules: {
          url: '/itam/core/discovery_exclusion_rules/',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        discovery_settings: {
          url: '/itam/core/discovery_setting/',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        discovery_status: {
          url: '/itam/autodiscover/discoveryscore',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        remote_collectors_and_agents: {
          url: '/itam/autodiscover/remotecollectorworker',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        scan_and_discover: {
          url: '/itam/discoveryhub',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        unprocessed_device_records: {
          url: '/itam/core/unmatcheddevice',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },

        # Credential Management
        aws_roles: {
          url: '/itam/rowmgmt/aws_role',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        secret_settings: {
          url: '/itam/core/secret_settings',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        preferred_credentials: {
          url: '/itam/autodiscover/preferredcredential',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        secret_vault: {
          url: '/itam/core/secret',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },

        # CMDB
        archived_object: {
          url: '/itam/core/archivedobject',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        asset_tags: {
          url: '/itam/core/tag',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        auto_clean_rules: {
          url: '/itam/core/automationrules',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        ci_profiles: {
          url: '/itam/core/device_name_profile',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        d42_custom_fields: {
          url: '/itam/core/affinitygroup_custom_key',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        enrich_ai_data: {
          url: '/itam/core/enricheddata',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        image_files: {
          url: '/itam/core/imgfile',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        ip_operations: {
          url: '/itam/core/bulk_ip',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        ipam: {
          url: '/itam/core/ipam_setting/',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        lifecycle_events: {
          url: '/itam/core/lifecycle_event',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        software_licensing: {
          url: '/itam/core/software_licensing_setting/',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        suppliers: {
          url: '/itam/core/supplier',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },
        cost_center: {
          url: '/itam/core/cost_center',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },

        # Infrastructure
        buildings: {
          url: '/itam/core/building',
          privilege: manage_cmdb_ws_level?,
          visible: VISIBILITY[:global_and_local]
        },
        rooms: {
          url: '/itam/core/room',
          privilege: manage_cmdb_ws_level?,
          visible: VISIBILITY[:global_and_local]
        },
        racks: {
          url: '/itam/core/rack',
          privilege: manage_cmdb_ws_level?,
          visible: VISIBILITY[:global_and_local]
        },
        rack_settings: {
          url: '/itam/core/rack_settings',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        },

        # Data center
        telco_circuits: {
          url: '/itam/core/telcocircuit',
          privilege: manage_cmdb_ws_level?,
          visible: VISIBILITY[:global_and_local]
        },
        power_circuits: {
          url: '/itam/core/powercircuit',
          privilege: manage_cmdb_ws_level?,
          visible: VISIBILITY[:global_and_local]
        },
        power_settings: {
          url: '/itam/core/power_settings',
          privilege: manage_cmdb?,
          visible: VISIBILITY[:global_only]
        }
      }
    end

    def d42_configuration_group
      return {
        "discovery_hub": %w(ad_user_sync cloud_accounts device_ignore_rules discovery_exclusion_rules discovery_settings discovery_status remote_collectors_and_agents scan_and_discover unprocessed_device_records),
        "credential_management": %w(aws_roles secret_settings preferred_credentials secret_vault),
        "cmdb": %w(archived_object asset_tags auto_clean_rules ci_profiles contract_type d42_custom_fields enrich_ai_data image_files ip_operations ipam lifecycle_events purchase_order-fields software_licensing suppliers cost_center),
        "infrastructure": %w(locations buildings rooms racks rack_settings),
        "data_center": %w(telco_circuits power_circuits power_settings)
      }
    end

    # New nested layout with ITSM items ! (new signups)
    ADMIN_GROUP = {
      "account-settings": %w(account account_mode billing manage_workspace manage_entities workspace_settings rebranding security sd_settings instance_management sandbox day_pass audit_logs email-notifications data_archival data_usage),
      "user": %w(agent role departments companies department-fields company-fields contacts requesters user-fields cab agent_group requester_group contact_group work_schedules),
      "freddy_ai": %w(freddy),
      "channels": {
        "email": %w(email_settings_and_mailboxes),
        "chat": %w(servicebot_msteams servicebot_slack servicebot_gchat freshchat),
        "other_channels": %w(freshdesk_contact_center freshdesk support_portal feedback_widget status_page)
      },
      "service_management": {
        "helpdesk_settings": %w(business-hours sla_ola xla_policies priority-matrix field-manager form_template business_rules tags survey-settings freshsurvey-settings closure_rules change_lifecycle ticket_assignment_policies checklist_templates knowledge_base_settings),
        "service_request_management": %w(service_catalog service_catalog_admin document_templates employee_onboarding employee_offboarding employee_journeys),
        "change_management": %w(change_lifecycle change_risk_policy)
      },
      "automation_and_productivity": {
        "automation": %w(workflow supervisor orchestration_center scenario credential policies_rules skillset_management),
        "agent_productivity": %w(canned-response schedules gamification-settings email_commands_setting team-huddle collaborate),
        "extensibility": %w(apps connector_apps business_object)
      },
      "devops_management": %w{devops_tools},
      "configuration": %w(ci_types asset_types cloud_management saas_management discovery_hub product_catalogue vendors vendor-fields application_fields contract_type purchase_order-fields locations financial_management relationship_types),
      "it-operations-management": %w(alert_grouping alert_rules alert_integrations on_call_schedules manage_post_incident_reports alert_custom_fields service_health_status),
      "project-management": %w(project-fields project-collaboration import-from-jira project-integrations workload_management freshrelease)
    }.deep_freeze

    # NOTE : Used only for search key mapping when ITSM is enabled and in global ws, not for UI render
    GLOBAL_WS_ADMIN_GROUP = {
      "account-settings": %w(account account_mode billing manage_workspace manage_entities workspace_settings rebranding security sd_settings instance_management sandbox day_pass audit_logs email-notifications data_archival data_usage),

      "user": %w(agent role departments companies department-fields company-fields requesters user-fields cab requester_group contact_group work_schedules),

      "freddy_ai": %w(freddy),

      "channels": {
        "chat": %w(servicebot_msteams servicebot_slack servicebot_gchat freshchat),
        "other_channels": %w(freshdesk_contact_center freshdesk support_portal feedback_widget)
      },
      "service_management": {
        "helpdesk_settings": %w(business-hours sla_ola xla_policies field-manager business_rules survey-settings freshsurvey-settings checklist_templates knowledge_base_settings),
        "service_request_management": %w(service_catalog service_catalog_admin employee_onboarding employee_offboarding employee_journeys),
        "change_management": %w(change_risk_policy)
      },

      "automation_and_productivity": {
        "automation": %w(workflow supervisor orchestration_center credential policies_rules),
        "agent_productivity": %w(email_commands_setting team-huddle collaborate gamification-settings),
        "extensibility": %w(apps connector_apps business_object)
      },

      "devops_management": %w{devops_tools},

      "configuration": %w(ci_types asset_types cloud_management saas_management discovery_hub product_catalogue vendors vendor-fields application_fields contract_type purchase_order-fields locations financial_management relationship_types),
      "it-operations-management": %w(alert_custom_fields service_health_status),
      "project-management": %w(project-fields project-collaboration import-from-jira project-integrations workload_management freshrelease)
    }.deep_freeze

    # Sandbox specifics
    SB_ADMIN_GROUP = ADMIN_GROUP.dup
    SANDBOX_REMOVABLE_LIST = %w[billing account dispatcher observer].freeze
    CLONED_REMOVABLE_LIST = %w[billing account].freeze

    private

    def single_workspace?
      Workspace.single_workspace_mode
    end

    def admin_group_list
      group = ADMIN_GROUP.deep_dup
      group[:configuration] = d42_configuration_group if itam_powered_from_d42?
      apply_change_risk_grouping(group)
      group
    end

    def global_ws_admin_group
      group = GLOBAL_WS_ADMIN_GROUP.deep_dup
      group[:configuration] = d42_configuration_group if itam_powered_from_d42?
      group
    end

    def sb_admin_group
      group = SB_ADMIN_GROUP.deep_dup
      group[:'account-settings'] = group[:'account-settings'] - %w[account billing]
      apply_change_risk_grouping(group)
      group
    end

    def sandbox_removable_list
      SANDBOX_REMOVABLE_LIST
    end

    def cloned_removable_list
      CLONED_REMOVABLE_LIST
    end

    def requester_group_or_contact_group?(item)
      (item.eql?('requester_group') || item.eql?('contact_group')) && (local_workspace? && !single_workspace?)
    end

    def support_portal_one_liner_key
      return 'support_portal_msp' if msp_enabled?
      return 'support_portal_multi' if current_account.multiple_portals_feature_enabled?
      'support_portal'
    end
  end
end
