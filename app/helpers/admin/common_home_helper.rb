# frozen_string_literal: true

# New nested layout with new grid items in new ui (Currently new account only)
module Admin
  module CommonHomeHelper
    include Admin::GettingStartedHelper
    include Trial::Helper::BannerHelper
    include SubscriptionsHelper
    include ActionView::Helpers::NumberHelper
    include NewTagHelper

    VISIBILITY = { global_only: 1, local_only: 2, global_and_local: 3 }.freeze

    ######### Admin groups & Associated admin items Constant ########

    def new_admin_sections
      @new_admin_sections ||= get_new_features('admin_sections');
    end

    def new_admin_items
      @new_admin_items ||= get_new_features('admin_menu_items');
    end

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
      'agent': {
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
      data_archival: {
        open_keywords: [:archive, :ticket_archival]
      },
      data_usage: {
        open_keywords: [:data_usage, :usage_analytics, :data_consumption, :usage_report]
      },
      'survey-settings': {
        open_keywords: [:customer_survey]
      },
      'freshsurvey-settings': {
        open_keywords: [:customer_freshsurvey]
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
      connector_apps: {
        open_keywords: [:integrations, :list_all_apps, :custom_apps, :plugs, :freshplugs, :marketplace]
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
      discovery: {
        open_keywords: [:discovery, :probe, :block_list, :scan, :network_scan]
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
      service_catalog_admin: {
        open_keywords: [:service_item]
      },
      'agent_group': {
        closed_keywords: [:automatic_ticket_assignment, :set_businesshour_group, :add_new_group]
      },
      'requester_group': {
        closed_keywords: [:requester_group, :add_requester_group]
      },
      'contact_group': {
        closed_keywords: [:contact_group, :add_contact_group]
      },
      'contacts': {
        closed_keywords: [:contacts_import, :add_new_contact, :blocked_contact, :deleted_contact, :unverified_contact, :verified_contact]
      },
      'user-fields': {
        open_keywords: [:customize_new_user_form, :customize_new_requester_form, :customize_new_contact_form, :"contact-fields", :"requester-fields", :"agent-fields"]
      },
      'contract_type': {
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
      },
      checklist_templates: {
        open_keywords: [:checklist, :checklist_template, :task_checklist]
      },
    }.deep_freeze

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
      list_all_integrations:                      [:project_management, :bug_tracking, :time_tracking, :desktop_sharing, :remote_sharing],
      customer_survey:                            [:feedback],
      customer_freshsurvey:                       [:feedback, :csat, :esat, :nps, :satisfaction_survey, :customer_satisfaction, :employee_satisfaction, :assessments],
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
      employee_journeys:                          [:new_hire, :offboarding, :termination, :resignation, :crossboarding, :promotion, :demotion, :transfer, :relocation, :retirement, :contractor, :intern, :temporary, :full_time, :part_time, :contract, :permanent, :probation, :notice_period, :exit_interview],
      freddy:                                     [:conversational_support, :conversational_insights, :similar_incident_suggester, :solution_article_generator, :writing_assistant, :summary_generator, :reply_suggester, :freddy_for_quick_actions, :ticket_field_suggester, :alert_grouping],
      servicebot_msteams:                         [:servicebot, :teams, :va, :collaborate, :on_call_management, :on_call_notifications, :conversational_support, :freddy_self_service],
      servicebot_slack:                           [:servicebot, :slack, :va, :collaborate, :on_call_management, :project_collaboration, :on_call_notifications, :conversational_support, :freddy_self_service],
      servicebot_gchat:                           [:servicebot, :gchat, :google_chat, :va, :collaborate, :conversational_support],
      time_management:                            [:"time_tracking_settings.time_management", :"time_tracking_settings.time_tracking", :"time_tracking_settings.time_entries", :"time_tracking_settings.timer", :"time_tracking_settings.work_log", :"time_tracking_settings.auto_timer", :"time_tracking_settings.auto_timer_hypenated", :"time_tracking_settings.timesheet", :"time_tracking_settings.time_sheet_spaced", :"time_tracking_settings.week_start_day"],
      policies_rules:                             [:sla_ola, :xla_policies, :closure_rules, :business_rules, :supervisor, :"business-hours", :business_hours_multiple_locations, :multiple_business_hours, :operating_hours, :set_holiday_list, :configure_escalation_emails, :create_new_sla, :create_new_ola, :hourly_trigger, :automations, :workflows, :ticket_assignment_policies],
      change_risk_policy:                         [:risk, :assessment, :policy, :profile, :levels, :survey, :range, :threshold, :weights]
    }.deep_freeze

    ######### Constructing Admin Page ########
    def admin_link(items)
      custom_translate_strategy = current_account.esm_cloud_type? ? 'by_cloud_strategy' : 'by_strategy'
      items.map do |item|
        admin_item = admin_items[item.to_sym]
        next if admin_item[:local_module]
        next if !admin_item[:privilege] || (current_account.is_sandbox? && sandbox_removable_list.include?(item))   ## Skip according to the item privilege
        next if !admin_item[:privilege] || (current_account.cloned_account? && cloned_removable_list.include?(item)) ## Skip item for cloned account
        next if item.eql?('freshrelease') && ( current_account.features_included?(:fr_project) || !current_account.features_included?(:freshrelease) ) # don't render fr if newgen project
        next unless visible_module?(admin_item)
        expiry_in = [(current_account.get_sandbox_expiry_date.to_date - Time.zone.today).to_i, 0].max if item.eql?('sandbox') && current_account.ws_sandbox? && current_account.get_sandbox_expiry_date.present?
        if add_additional_class(item).eql?('sandbox-active') && expiry_in.present? && expiry_in <= 30
          link_content = <<-HTML
            <div class="img-outer"><i class = "admin-icon-#{ item.to_s }" ></i></div>
            <div class="admin-icon-text #{item.to_s} sandbox-expiry"><span>#{CustomTranslate.public_send(custom_translate_strategy,  "admin.home.index.#{item.to_s}")}</span><span class="ficon-show-activities expiriy-icon">#{I18n.t('date.days_generic', number: expiry_in)}</span><div class="sub-text">#{CustomTranslate.public_send(custom_translate_strategy, "admin.home.index.one_liner_info.#{item.to_s}")}</div></div>
          HTML
        else
          one_liner_info = admin_item[:one_liner_key] ? CustomTranslate.public_send(custom_translate_strategy, "admin.home.index.one_liner_info.#{admin_item[:one_liner_key]}") : CustomTranslate.public_send(custom_translate_strategy, "admin.home.index.one_liner_info.#{item.to_s}")
          one_liner_info = CustomTranslate.public_send(custom_translate_strategy, "admin.home.index.one_liner_info.#{admin_item[:local_one_liner_key]}") if !Workspace.current.try(:global_workspace?) && !single_workspace? && admin_item[:local_one_liner_key]
          link_content = <<-HTML
            <div class="img-outer"><i class = "admin-icon-#{item.to_s}" ></i></div>
            <div class="admin-icon-text #{item.to_s} #{add_additional_class(item)} #{add_new_tag_class(item, new_admin_items)}"><div class="admin-title-row #{freddy_ai_license_badge_class(item)}"><span class="#{add_span_class(admin_item)}">#{admin_item[:name_key] ? CustomTranslate.public_send(custom_translate_strategy, "admin.home.index.#{admin_item[:name_key]}") : CustomTranslate.public_send(custom_translate_strategy, "admin.home.index.#{item.to_s}")}</span>#{freddy_ai_license_label(item)}</div><div class="sub-text">#{one_liner_info}</div></div>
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
      end.join.html_safe
    end

    # Depending upon the mock for MSP we need to make changes in this hash mapping.
    # Based on this mapping Account settings or workspace settings is rendered in UI
    def build_admin_prefpane
      non_asset_plan = Subscription.fetch_by_account_id(current_account.id).non_asset_plan?
      local_group_title_changes = {
        'account-settings': 'workspace-settings',
        user: 'user_local',
        channels: 'channels_local'
      }.freeze
      admin_html = admin_group_list.map do |group_title, items|
        next if !cmdb_enabled? && group_title.eql?(:configuration)
        # nested child, level1, level2 and level3 combination
        if items.kind_of?(Hash)
          li_items = items.each_with_object(+'') do |key, values|
            url = get_link_items(key.second, non_asset_plan, group_title)
            next if url.blank?
            values << content_tag(:div,
              content_tag(:h2, "<span>#{ CustomTranslate.by_strategy("admin.home.index.#{admin_group_value(key.first)}") }</span>".html_safe, class: 'title') +
              content_tag(:ul, url, class: 'admin_icons').html_safe, class: 'sub-section')
          end
          next if li_items.blank?
        else # level1 and level2 combination
          url = get_link_items(items, non_asset_plan, group_title)
          next if url.blank?
        end

        # Dynamic title switching based on feature
        group_title = local_group_title_changes[group_title] if !Workspace.current.try(:global_workspace?) && !single_workspace? && local_group_title_changes[group_title]
        group_title = 'project_and_workload_management' if group_title.eql?(:'project-management') && workload_management_admin?
        li_content = li_items.present? ? li_items.html_safe : content_tag(:ul, url, class: 'admin_icons').html_safe

        # Business Agent addon trial banner
        business_agent_addon_trial_banner = retrieve_banner_content(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID) if subscription_trial_banner_enabled?(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID) && (group_title.eql?(:user) || (group_title.eql?('user_local') && Workspace.current.business_workspace?))

        content_tag(:div,
          content_tag(:h3, "<span>#{ CustomTranslate.by_strategy("admin.home.index.#{admin_group_value(group_title)}") }</span>".html_safe, class: 'title') +
          content_tag(:p, "#{ CustomTranslate.by_strategy("admin.home.index.new_admin_#{group_title.to_s}_description") }") +
          business_agent_addon_trial_banner +
          li_content, class: "admin #{ cycle('odd', 'even') } #{group_title} #{add_new_tag_class(group_title.to_s, new_admin_sections)}")
      end

      admin_html.join.html_safe
    end

    def add_additional_class(item)
      return unless item.eql?('sandbox') and current_account.ws_sandbox?
      'sandbox-active'
    end

    def add_span_class(admin_item)
      admin_item[:new_pill_hide] ? 'new-pill-hide' : ''
    end

    def freddy_ai_license_label(item)
      return '' unless show_freddy_ai_license_badge?(item)

      "<span class=\"ai-license-badge\">#{I18n.t('admin.home.index.ai_licenses_available')}</span>"
    end

    def freddy_ai_license_badge_class(item)
      return '' unless show_freddy_ai_license_badge?(item)

      'has-license-badge'
    end

    def show_freddy_ai_license_badge?(item)
      item.to_s == 'freddy' && current_account.show_freddy_copilot_notifications? && current_account.admin_eligible_for_copilot_banner?
    end

    def get_link_items(items, non_asset_plan, group_title)
      if non_asset_plan && (group_title.eql?(:configuration) || group_title.eql?(:user))
        group_title.eql?(:configuration) ? admin_link(items - %w[locations discovery_hub]) : admin_link(items + ['locations'])
      else
        admin_link(items)
      end
    end

    def manage_cmdb?
      cmdb_enabled? && privilege?(:manage_configuration_settings)
    end

    # Workspace-level CAM (Configure Asset Management) privilege check
    # Returns true if user has manage_configuration_settings privilege in any workspace
    def manage_cmdb_ws_level?
      cmdb_enabled? && current_user.privileged_workspaces_cache(:manage_configuration_settings).present?
    end

    def visible_module?(admin_item)
      return true if single_workspace?
      case admin_item.dig(:visible)
      when VISIBILITY[:global_only]
        Workspace.current.global_workspace?
      when VISIBILITY[:local_only]
        !Workspace.current.global_workspace?
      else
        true
      end
    end

    def admin_group_value(group_title)
      group_title.eql?(:configuration) ? ci_type_to_asset_type(group_title.to_s) : group_title.to_s
    end

    ###########################################

    ###### Generating Admin UI Keywords #######

    def generate_keywords_hash
      keywords_hash = Hash.new
      admin_group = (current_account.is_sandbox? || current_account.cloned_account?) ? sb_admin_group : admin_group_list
      admin_group = global_ws_admin_group if Workspace.current.global_workspace?
      admin_group.each do |_group_name, items|
        if items.kind_of?(Hash) # For nested levels
          items.each do |_sub_key, subitems|
            keywords_hash.merge!(keywords(subitems))
          end
        else
          keywords_hash.merge!(keywords(items))
        end
      end
      keywords_hash
    end

    def keywords(admin_items_array)
      admin_items_array.each_with_object({}) do |item, kw_items|
        ## Skip according to the item privilege
        next unless admin_items[item.to_sym][:privilege]
        next unless visible_module?(admin_items[item.to_sym])
        next if requester_group_or_contact_group?(item)
        ## Item URL
        url = admin_items[item.to_sym][:url]
        meta = KEYWORDS_META[item.to_sym]

        ## `:name_key` value also has to get included for search
        admin_item = admin_items[item.to_sym]
        _key = admin_item[:name_key] ? CustomTranslate.by_strategy("admin.home.index.#{admin_item[:name_key]}") : CustomTranslate.by_strategy("admin.home.index.#{item.to_s}")

        kw_items[_key] = [url, "admin-icon-#{item}"].concat(meta.blank? ? [] : [meta.map { |e| CustomTranslate.by_strategy("admin.home.keywords.#{e}") }])

        ## if item has keywords
        if (kw_item = ADMIN_KEYWORDS[item.to_sym]).present?
          # Collecting open items
          (kw_item[:open_keywords] || []).each do |kw|
            kw_items.merge!(collect_keywords(kw, url, item))
          end

          # Collecting privilege based meta items
          (kw_item[:closed_keywords] || []).each do |kw|
            kw_items.merge!(collect_keywords(kw, (admin_items[kw][:url] || url), item)) if admin_items[kw][:privilege].nil? || admin_items[kw][:privilege]
          end
        end
      end
    end

    def collect_keywords(keyword, url, item)
      meta = KEYWORDS_META[keyword.to_sym]
      item_value = [url, "admin-icon-#{item}"]
      item_value << (meta || []).map { |e| CustomTranslate.by_strategy("admin.home.keywords.#{e}") }

      Hash[CustomTranslate.by_strategy("admin.home.keywords.#{keyword}"), item_value]
    end

    def get_gallery_url
      (current_account.freshid_org_v2_enabled? && '/a/admin/marketplace/gallery?route=home') || '/integrations/applications'
    end
    ############################################

    private

    def can_manage_ws_account_level?
      current_user.privilege?(:admin_tasks, nil, options: {account_level_access: true}) || current_user.privilege?(:manage_workspace, nil, options: {account_level_access: true})
    end

    def can_manage_ws?
      current_user.privilege?(:manage_workspace)
    end

    def can_view_agents?
      current_user.privilege?(:view_agents)
    end

    def can_manage_agents?
      current_user.privilege?(:manage_agents)
    end

    def admin_tasks_privilege?
      privilege?(:admin_tasks)
    end

    def helpdesk_agent?
      current_user.helpdesk_agent?
    end

    def manage_contacts_privilege?
      privilege?(:manage_contacts)
    end

    def can_view_policies_rules?
      privilege?(:manage_business_calendars_and_sla_policies) || (feature?(:business_hours) && privilege?(:manage_business_calendars_and_sla_policies)) || privilege?(:manage_supervisor_rules) || (current_account.business_rules_enabled? && privilege?(:manage_dispatch_rules)) || privilege?(:manage_closure_rules) || (can_view_assignment_policies? && feature?(:route_iq))
    end

    def can_view_assignment_policies?
      privilege?(:view_assignment_policies)
    end

    def manage_email_settings_privilege?
      privilege?(:manage_email_settings)
    end

    def cmdb_enabled?
      current_account.ham_enabled?
    end

    def global_workspace?
      Workspace.current.try(:global_workspace?)
    end

    def local_workspace?
      !global_workspace?
    end

    def business_agent?
      Account.current.business_agent_type_addon? && User.current.business_agent?
    end

    def current_ws_id
      Workspace.current.try(:display_id)
    end

    def can_switch_account_mode?
      !multi_account_msp_enabled? && current_account.features_included?(:msp_enable) && !current_account.has_sandbox? && !current_account.is_sandbox? && !Account.current.business_agent_type_addon? && !Account.current.esm_cloud_type?
    end

    def workload_management_admin?
      current_account.workload_management? && (current_user.is_account_admin? || current_user.privilege?(:admin_tasks))
    end

    def can_view_change_risk_policy?
      privilege?(:view_change_risk_policies) || privilege?(:view_change_risk_profiles) || privilege?(:view_change_risk_level) || privilege?(:view_change_risk_survey)
    end

    def apply_change_risk_grouping(group)
      if Account.current.itsm_change_risk_mgmt?
        group[:"service_management"][:"helpdesk_settings"] -= ['change_lifecycle']
      else
        group[:"service_management"].delete(:"change_management")
      end
    end

    def manage_work_schedule?
      (current_user.is_account_admin? || current_user.privilege?(:admin_tasks)) && (current_account.work_schedule_enabled?)
    end

    def freddy_features?
      current_user.privilege?(:admin_tasks) && current_account.plan_name.in?([:enterprise, :pro, :businessteampro])
      # check if essentials plan needs to be added here for freddy
    end

    def service_catalog_url
      Workspace.current.try(:global_workspace?) ? resource_locator(:admin_catalog_items, :index) : resource_locator(:catalog_items, :index)
    end

    def service_catalog_privilege?
      current_user.privilege?(:admin_tasks, options: {account_level_access: true}) || (current_account.features_included?(:service_catalog) && (privilege?(:edit_service_catalog)))
    end

    def day_pass_url
      Ember::PathConstants::DAY_PASS_PATH
    end

    def csat_survey_serv?
      current_account.csat_survey_serv? && current_account.features_included?(:surveys) && (privilege?(:manage_customer_satisfaction_surveys) || privilege?(:view_surveys))
    end

    def requester_group_or_contact_group?(_item)
      raise NotImplementedError
    end

    def single_workspace?
      raise NotImplementedError
    end

    def admin_group_list
      raise NotImplementedError
    end

    def global_ws_admin_group
      raise NotImplementedError
    end

    def sb_admin_group
      raise NotImplementedError
    end

    def sandbox_removable_list
      raise NotImplementedError
    end

    def cloned_removable_list
      raise NotImplementedError
    end
  end
end
