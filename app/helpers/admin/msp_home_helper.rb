# frozen_string_literal: true

# New nested layout with new grid items in new ui (Currently new account only)
module Admin
  module MspHomeHelper
    include Admin::CommonHomeHelper

    ######### Admin Items ########
    def admin_items
      @admin_items ||= begin
        {
          account: {
            url: '/account',
            privilege: privilege?(:manage_account),
            visible: VISIBILITY[:global_only]
          },
          cancel_service: {
            url: '/account/cancel'
          },
          billing: {
            url: current_account.subscription_url,
            privilege: privilege?(:manage_account),
            visible: VISIBILITY[:global_only]
          },
          apps: {
            url: get_gallery_url,
            privilege: helpdesk_agent?,
            visible: (admin_tasks_privilege? || can_manage_ws?) ? VISIBILITY[:global_only] : VISIBILITY[:global_and_local]
          },
          'day_pass': {
            url: day_pass_url,
            privilege: privilege?(:manage_account) && (!current_account.subscription_from_cache.sprout?),
            visible: VISIBILITY[:global_only]
            # Day passes should not be available for sprout. Inorder to avoid queries to subscriptions and subscription_plans tables, we have the feature check
          },
          sd_settings: {
            url: '/admin/servicedesk-settings',
            privilege: admin_tasks_privilege? && current_account.mee_multiple_portals_erm?,
            visible: VISIBILITY[:global_only]
          },
          'email-notifications': {
            url: resource_locator('email_notifications', :index),
            privilege: privilege?(:manage_email_settings)
          },
          'priority-matrix': {
            url: resource_locator('admin_priority_matrices', :index),
            privilege: current_account.features_included?(:priority_matrix) && privilege?(:manage_dispatch_rules),
            visible: VISIBILITY[:global_and_local]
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
          security: {
            url: '/admin/security',
            privilege: admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          agent: {
            url: '/agents',
            privilege: current_user.user_workspaces(:view_agents).present?,
            pjax: true,
            visible: VISIBILITY[:global_only]
          },
          add_new_agent: {
            url: '/agents/new'
          },
          role: {
            url: '/a/admin/roles',
            privilege: feature?(:custom_roles) && current_user.user_workspaces(:view_roles).present?,
            visible: VISIBILITY[:global_only]
          },
          add_new_agent_role: {
            url: 'a/admin/roles/new',
            visible: VISIBILITY[:global_only]
          },
          'companies': {
            url: '/itil/departments',
            privilege: current_user.user_workspaces(:view_department).present?,
            visible: VISIBILITY[:global_only]
          },
          'department-fields': {
            url: '/admin/department_fields',
            privilege: admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          service_catalog: {
            url: service_catalog_url,
            privilege: feature?(:service_catalog) && service_catalog_privilege?,
            visible: VISIBILITY[:global_only]
          },
          'user-fields': {
            url: '/admin/user_fields',
            privilege: admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          'contacts': {
            url: '/itil/requesters/filter/all',
            privilege: current_user.user_workspaces(:view_contacts).present?,
            pjax: true,
            visible: VISIBILITY[:global_only]
          },
          'contacts_import': {
            privilege: manage_contacts_privilege?,
            visible: VISIBILITY[:global_only]
          },
          add_new_contact: {
            url: '/itil/requesters/new',
            privilege: manage_contacts_privilege?,
            visible: VISIBILITY[:global_only]
          },
          blocked_contact: {
            url: '/itil/requesters/filter/blocked',
            privilege: manage_contacts_privilege?,
            visible: VISIBILITY[:global_only]
          },
          deleted_contact: {
            url: '/itil/requesters/filter/deleted',
            privilege: manage_contacts_privilege?,
            visible: VISIBILITY[:global_only]
          },
          unverified_contact: {
            url: '/itil/requesters/filter/unverified',
            privilege: manage_contacts_privilege?,
            visible: VISIBILITY[:global_only]
          },
          verified_contact: {
            url: '/itil/requesters/filter/verified',
            privilege: manage_contacts_privilege?,
            visible: VISIBILITY[:global_only]
          },
          contact_group: {
            url: url_generator('/admin/requester_groups'),
            privilege: current_user.user_workspaces(:view_contacts).present?,
            visible: VISIBILITY[:global_and_local]
          },
          add_contact_group: {
            url: url_generator('/admin/requester_groups/new'),
            privilege: manage_contacts_privilege?,
            visible: VISIBILITY[:global_only]
          },
          form_template: {
            url: resource_locator('admin_form_templates', :index),
            privilege: current_account.features_included?(:form_templates) && privilege?(:manage_ticket_templates),
            one_liner_key: 'form_template_tickets',
            visible: VISIBILITY[:global_and_local]
          },
          agent_group: {
            url: resource_locator('agent_groups', :index),
            privilege: privilege?(:view_agents),
            visible: VISIBILITY[:global_only]
          },
          automatic_ticket_assignment: {
            privilege: feature?(:round_robin)
          },
          set_businesshour_group: {
            privilege: feature?(:multiple_business_hours) && privilege?(:manage_business_calendars_and_sla_policies)
          },
          add_new_group: {
            url: '/groups/new',
            privilege: privilege?(:manage_agents)
          },
          email_settings_and_mailboxes: {
            url: resource_locator('admin_email_configs', :index),
            privilege: manage_email_settings_privilege?,
            visible: VISIBILITY[:global_and_local],
            one_liner_key: 'email_settings_and_mailboxes_v2'
          },
          multiple_mailboxes: {
            privilege: feature?(:multiple_emails)
          },
          custom_mailbox: {
            privilege: current_account.features_included?(:mailbox)
          },
          support_portal: {
            url: url_generator('/a/admin/portals'),
            privilege: admin_tasks_privilege?,
            name_key: 'multi-portals',
            one_liner_key: 'support_portal',
            visible: VISIBILITY[:global_only]
          },
          'business-hours': {
            url: resource_locator('admin_business_calendars', :index),
            privilege: feature?(:business_hours) && privilege?(:manage_business_calendars_and_sla_policies)
          },
          sla_ola: {
            url: resource_locator('sla_policies', :index),
            privilege: privilege?(:manage_business_calendars_and_sla_policies),
            new_pill_hide: false
          },
          create_new_sla: {
            url: resource_locator('sla_policy', :new),
            privilege: feature?(:customer_slas)
          },
          create_new_ola: {
            url: '/helpdesk/ola_policies/new',
            privilege: feature?(:customer_olas)
          },
          'field-manager': {
            url: resource_locator('field_templates', :index),
            privilege: privilege?(:manage_fields_and_tags),
            pjax: true
          },
          'schedules': {
            url: resource_locator('schedules', :index),
            privilege: current_account.features_included?(:scheduler) && privilege?(:schedule_tickets),
            visible: VISIBILITY[:local_only]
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
          tags: {
            url: resource_locator('tags', :index),
            privilege: privilege?(:manage_fields_and_tags),
            visible: VISIBILITY[:global_only]
          },
          closure_rules: {
            url: resource_locator('admin_layout_closure_rules', :index),
            privilege: privilege?(:manage_closure_rules),
            one_liner_key: 'closure_rules_tickets',
            visible: VISIBILITY[:global_only]
          },
          orchestration_center: {
            url: '/admin/orchestration_center',
            privilege: (current_account.workflow_apps? || current_account.workflow_orchestration?) && admin_tasks_privilege?,
            visible: VISIBILITY[:global_only]
          },
          business_rules: {
            url: url_generator('/admin/business_rules'),
            privilege: current_account.business_rules_enabled? && privilege?(:manage_dispatch_rules)
          },
          workflow: {
            url: resource_locator('admin_automators', :index),
            privilege: (privilege?(:manage_dispatch_rules) || privilege?(:manage_alert_workflows)) && Account.current.workflow_feature_enabled?,
            visible: privilege?(:manage_dispatch_rules) ? VISIBILITY[:global_and_local] : VISIBILITY[:local_only]
          },
          supervisor: {
            url: resource_locator('admin_supervisor_rules', :index),
            privilege: privilege?(:manage_supervisor_rules),
            name_key: 'new_admin_supervisor'
          },
          credential:{
            url: url_generator('/admin/credentials'),
            privilege: privilege?(:manage_credentials)
          },
          email_commands_setting: {
            url: '/admin/email_commands_settings',
            privilege: privilege?(:manage_email_settings),
            visible: VISIBILITY[:global_only]
          },
          servicebot_msteams: {
            url: '/a/admin/msteams',
            privilege: admin_tasks_privilege? && (Workspace.current.try(:display_id) == Client::MSP_CLIENT_DISPLAY_ID),
            ember_route: true,
            visible: VISIBILITY[:local_only]
          },
          servicebot_slack: {
            url: '/a/admin/slack',
            privilege: admin_tasks_privilege? && (Workspace.current.try(:display_id) == Client::MSP_CLIENT_DISPLAY_ID),
            ember_route: true,
            visible: VISIBILITY[:local_only]
          },
          'canned-response': {
            url: resource_locator('folders', :index),
            privilege: (privilege?(:manage_tickets) || privilege?(:manage_canned_responses)) &&
              Account.current.msp_canned_resp_ui_v2?,
            pjax: true,
            visible: VISIBILITY[:global_and_local]
          },
          'time_management': {
            url: '/b/admin/time-management',
            privilege: current_account.advanced_time_tracking? && admin_tasks_privilege?,
            react_route: true,
            visible: VISIBILITY[:global_only]
          }
        }
      end
    end

    # New nested layout with MSP items ! (new signups)
    ADMIN_GROUP = {
      "account-settings": %w(account billing sd_settings day_pass email-notifications data_usage),
      "user": %w(agent role department-fields user-fields agent_group contact_group),
      "channels": {
        "chat": %w(servicebot_msteams servicebot_slack),
        "email": %w(email_settings_and_mailboxes),
        "other_channels": %w(support_portal)
      },
      "service_management": {
        "helpdesk_settings": %w(business-hours sla_ola priority-matrix field-manager tags survey-settings freshsurvey-settings closure_rules form_template business_rules knowledge_base_settings),
        "service_request_management": %w(service_catalog)
      },
      "automation_and_productivity": {
        "automation": %w(workflow supervisor orchestration_center credential),
        "extensibility": %w(apps),
        "agent_productivity": %w(time_management schedules canned-response)
      }
    }.deep_freeze

    # NOTE : Used only for search key mapping when MSP is enabled and in global ws, not for UI render
    GLOBAL_WS_ADMIN_GROUP = {
      "account-settings": %w(account billing sd_settings day_pass email-notifications data_usage),
      "user": %w(agent role department-fields user-fields contact_group agent_group),
      "channels": {
        "chat": %w(servicebot_msteams servicebot_slack),
        "email": %w(email_settings_and_mailboxes),
        "other_channels": %w(support_portal)
      },
      "service_management": {
        "helpdesk_settings": %w(business-hours sla_ola priority-matrix field-manager tags survey-settings freshsurvey-settings closure_rules form_template business_rules knowledge_base_settings),
        "service_request_management": %w(service_catalog)
      },
      "automation_and_productivity": {
        "automation": %w(workflow supervisor orchestration_center credential),
        "extensibility": %w(apps),
        "agent_productivity": %w(time_management canned-response)
      }
    }.deep_freeze

    def get_link_items(items, _non_asset_plan, _group_title)
      admin_link(items)
    end

    private

    # In msp single workspace is not available
    def single_workspace?
      false
    end

    def admin_group_list
      ADMIN_GROUP
    end

    def global_ws_admin_group
      GLOBAL_WS_ADMIN_GROUP
    end

    def sb_admin_group
      {}
    end

    def sandbox_removable_list
      []
    end

    def cloned_removable_list
      []
    end

    def requester_group_or_contact_group?(_item)
      nil
    end

    def service_catalog_url
      resource_locator(:catalog_items, :index)
    end
  end
end
