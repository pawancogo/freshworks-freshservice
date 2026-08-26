# frozen_string_literal: true
require 'html_page/capture'

module ModernUiHelper
  # Used to get accesstoken
  include Marketplace::ApiUtil
  include YirHelper
  include Mobile::Controllers::JwsHelper
  include DewHelper

  MKP_REDIRECT_PATH = '/a/admin/marketplace/gallery/rd'
  LIST_AUTO_REFRESH_DEFAULT_DELAY = 7000 # In milliseconds
  SKIP_USER_FIELDS = %w( description address department reporting_manager email department_head change_department_head time_zone time_format language)
  INSTALLED_APPS_WITH_INPUT_CONFIGS = %i(google_drive freshrelease one_drive).freeze

  def render_ember_app(name, &block)
    EmberCli[name].build
    markup_capturer = HtmlPage::Capture.new(self, &block)
    head, body = markup_capturer.capture
    render html: EmberCli[name].index_html(head: head, body: body).html_safe
  end

  def bootstrap_account
    portal = {
      id: current_portal.id,
      name: current_portal.name,
      host: current_portal.host,
      default: current_portal.main_portal?,
      ssl_enabled: current_portal.ssl_enabled?,
      preferences: current_portal.preferences,
      helpdesk_logo: current_portal.logo_url,
      fav_icon_url: current_portal.fav_icon_url,
      template_preferences: portal_preferences,
      va_testing_config: current_portal.va_testing_config
    }

    marketplace = {
      mkp_api_key: MarketplaceConfig::DATA_PIPE_KEY,
      mkp_region: MarketplaceConfig::MKP_REGION,
      pod: PodConfig['CURRENT_POD'],
      tenant_id: MarketplaceConfig::TENANT_ID,
      freshparent_url: MarketplaceConfig::FRESHPARENT_URL,
      is_freshplugs_available: Integrations::Application.freshplugs(current_account).size > 0,
      marketplace_encrypted_param: current_account.encrypt_marketplace_gallery_data(),
      auth_token: auth_token,
      global_data: {
        logged_in: marketplace_logged_in_payload,
        # TODO: Modify the payload to contain the user attribute and merge the additional values
        domain: { domainName: current_account.full_domain, hostName: current_account.host, cname: current_account.main_portal_from_cache.portal_url }
      },
      workspace_level_app_installation_enabled: current_account.workspace_level_app_installation_enabled?
    }

    csat_survey = {
      cdn_domain: Csat::SURVEY_SERV_CONFIG[:cdn_domain],
      micro_frontend_domain: Csat::SURVEY_SERV_CONFIG[:micro_frontend_domain],
      iframe_origin: Csat::SURVEY_SERV_CONFIG[:iframe_origin_url],
      api_host: Csat::SURVEY_SERV_CONFIG[:host]
    }
    account = {
      id: current_account.id,
      instance_id: current_account.cloned_instance&.id,
      full_domain: current_account.full_domain,
      helpdesk_name: current_account.helpdesk_name,
      organisation_domain: current_account.organisation_domain,
      name: current_account.name,
      time_zone: current_account.time_zone,
      language: current_account.language,
      product: AppConfig[:app_name].downcase,
      date_format: current_account.account_additional_settings_from_cache.date_format,
      time_format: current_account.time_format,
      currency_symbol: current_account.currency_symbol,
      supported_languages: current_account.supported_languages,
      custom_translations: CustomTranslate.module_names,
      sandbox_account: current_account.is_sandbox?,
      system_user: { id: current_account.system_user_from_cache.id, name: current_account.system_user_from_cache.name },
      im_sandbox: current_account.cloned_account?,
      marketplace: marketplace,
      projects_under_migration: BaseRedis.get_key(Export::Project::Constants::MIGRATION_FLAG % {account_id: current_account.id}).to_s.to_bool,
      tinymce_editor_hosting_mode: BaseRedis.get_key(Itil::RedisKeys::TINYMCE_EDITOR_HOSTING_MODE).presence || 'self-hosted',
      public_url_restricted: current_account.public_url_restricted?,
      collaboration_enabled: current_account.collaboration_enabled?,
      is_thp_enabled: current_account.try_higher_plan_enabled?,
      show_recommended_features: !current_account.esm_cloud_type?,
      is_freshid_v2_account: current_account.freshid_org_v2_enabled?,
      email_fonts: current_account.account_additional_settings_from_cache.email_template_settings,
      is_single_ws_mode: current_account.workspaces.single_workspace_mode,
      is_single_entity_mode: current_account.single_entity_mode?,
      more_than_one_workspace: current_account.more_than_one_workspace?,
      has_sandbox_account: current_account.has_sandbox?,
      is_support_v2_account: current_account.support_v2_enabled?,
      is_sandbox_account: current_account.is_sandbox?,
      cloud_type: current_account.esm_cloud_type? ? (current_account.subscription_from_cache.cloud_type.presence || {}) : {},
      is_employee_onboarding_enabled: current_account.employee_onboarding_toggle_enabled?,
      va_summarize_enabled: current_account.va_summarize_enabled?,
      virtual_agent_portal_enabled: current_account.virtual_agent_portal_enabled?,
      multiturn_support_in_slack_channel: current_account.multiturn_support_in_slack_channel?,
      subscription_creation_failed: current_account.subscription_creation_failed?,
      freddy_ai_keys: {
        registry_url: Freddy.ai_platform_registry_url,
        domain: Freddy.domain
      },
      ai_studio: {
        registry_url: MlServiceConfig[:ai_studio][:registry_url]
      },
      copilot: {
        cdn_url: MlServiceConfig[:copilot][:cdn_url]
      },
      va_portal_mfe: {
        registry_url: va_portal_mfe_registry_url
      },
      kbase_insights_temp_flag_enabled: current_account.kbase_insights_temp_flag_enabled?,
      freddy_configs: {
        sa_generator_enabled: current_account.sa_generator_enabled?,
        email_bot_enabled: current_account.email_bot_enabled?,
        writing_assistant_enabled: current_account.writing_assistant_enabled?,
        va_summarize_enabled: current_account.va_summarize_enabled?,
        virtual_agent_portal_enabled: current_account.virtual_agent_portal_enabled?,
        response_suggester_enabled: current_account.response_suggester_enabled?,
        ticket_summary_enabled: current_account.ticket_summary_enabled?,
        ticket_resolution_notes_enabled: current_account.ticket_resolution_notes_enabled?,
        similar_incident_suggester_enabled: FreddyConfigs.similar_incident_suggester_enabled?,
        initiating_change_suggester_enabled: FreddyConfigs.initiating_change_suggester_enabled?,
        ticket_field_suggester_feature: FreddyConfigs.can_toggle_ticket_field_suggester?,
        is_tfs_enabled: current_account.tfs_enabled?,
        freddy_insights_enabled: current_account.freddy_insights_enabled?,
        freddy_insight_feature_enabled: current_account.freddy_insights_feature?,
        freddy_insights_config_enabled: FreddyConfigs.freddy_insights?,
        freddy_test_case_generator_enabled: current_account.test_case_generator_enabled?,
        freddy_configs_enabled: current_account.freddy_configs_enabled?,
        freddy_copilot_enabled: current_account.freddy_copilot_addon?,
        geo_limitation_consent: FreddyConfigs.geo_limitation_consent?,
        freddy_copilot_lic_count: current_account.co_pilot_lic_count,
        freddy_copilot_used_lic_count: current_account.used_co_pilot_count,
        show_freddy_ai_roles: current_account.freddy_addons_enabled?,
        freddy_migration_enterprise_addon: current_account.freddy_migration_enterprise_addon?,
        skip_freddy_addon_check: current_account.freddy_copilot_exception?,
        freddy_translations_enabled: current_account.freddy_translations_enabled?,
        freddy_post_incident_report_enabled: FreddyConfigs.freddy_post_incident_report_enabled?,
        survey_assist_enabled: current_account.survey_assist_enabled?,
        freddy_insights_feature: current_account.freddy_insights_feature?,
        freddy_insights_rca_enabled: current_account.freddy_insights_enabled?,
        insights_layouts_enabled: current_account.freddy_insights_enabled?,
        insights_enablement_time: FreddyConfigs.insights_enablement_time,
        prompts_enabled_account: current_account.prompts_enabled_account?,
        can_show_insights: current_account.can_show_insights?,
        freddy_insights_popup_enabled: current_account.freddy_insights_popup_enabled?,
        kbase_insights_config: FreddyConfigs.kbase_insights?,
        kbase_insights_toggle_eligible:  current_account.kbase_insights_toggle_eligible?,
        kbase_insights_page_visible: current_account.kbase_insights_page_visible?,
        agent_skills_configured: current_account.agent_skills_configured?,
        kbase_insights_beta_tag_disabled: current_account.kbase_insights_beta_tag_disabled?,
        freddy_agent_skill_enabled: FreddyConfigs.agent_skill_routing_enabled?,
        freddy_agent_skill_state: SkillCore::AgentSkillsHelper.get_agent_skills_config_state,
        freddy_skillset_enabled: FreddyConfigs.skillset_config_enabled?,
        freddy_training_completed: FreddyConfigs.skillset_training_completed?,
        freddy_skillset_training_started_at: FreddyConfigs.skillset_config[:training_started_at]
      },
      ai_agent_deployed_channels: current_account.chat_ai_agent_deployed_channels,
      mee_reply_using_ai: current_account.mee_reply_using_ai?,
      delegate_eob_eof: !current_account.skip_delegate_eob_eof?,
      solution_folder_hierarchy_allowed: current_account.solution_folder_hierarchy_allowed?,
      change_sla_policy_enabled: current_account.change_sla_policy_enabled?,
      problem_sla_policy_enabled: current_account.problem_sla_policy_enabled?,
      slack_uninstall_in_progress: current_account.channel_installation_disabled?(:service_bot_slack),
      msteams_uninstall_in_progress: current_account.channel_installation_disabled?(:msteams),
      shm_reports_enabled: current_account.show_shm_reports?,
      na_region_signup: current_account.na_region_signup?,
      max_workspaces_limit: Account.current.max_workspaces_limit,
      old_sandbox: current_account.old_sandbox?,
      list_auto_refresh_delay: list_auto_refresh_delay,
      mode: current_account.mode,
      csat_survey: csat_survey,
      region: CommonConstants::POD_REGION_MAPPINGS[PodConfig['CURRENT_REGION']],
      shard_region: PodConfig['CURRENT_REGION'],
      dew_styles_path: dew_assets_path('dew-styles'),
      modern_text_editor_enabled_previously: current_account.modern_text_editor_enabled_previously?,
      dew_freddy_icon_enabled: dew_freddy_icon_enabled?,
      is_client_list_view: true,
      journeys_enabled: current_account.journeys_enabled?,
      virtual_agent_with_esm: current_account.virtual_agent_with_esm?,
      chat_ai_agent_studio_enabled: current_account.chat_ai_agent_studio_enabled?,
      checklist_enabled: current_account.checklist_enabled?,
      im_detached_sandbox: current_account.detached_clone_account?,
      im_enabled: current_account.instance_management_enabled?
      # ssl_enabled: current_account.main_portal_from_cache.ssl_enabled?
      # email_fonts: current_account.account_additional_settings_from_cache.email_template_settings,
      # date_format: current_account.account_additional_settings_from_cache.date_format,
      # show_footer: current_account.show_footer?
    }

    latest_trial_subscription = current_account.trial_subscriptions.last
    subscription = {
      # agent_limit: current_account.subscription_from_cache.agent_limit,
      state: current_account.subscription_from_cache.state,
      subscription_plan: current_account.subscription_from_cache.subscription_plan.name,
      non_asset_plan: current_account.subscription_from_cache.non_asset_plan?,
      trial_days: current_account.subscription_from_cache.trial_days,
      account_in_trail: current_account.subscription_from_cache.trial?,
      trial_expired: current_account.subscription_from_cache.trial_expired?,
      ubx_subscription_id: current_account.subscription_from_cache.ubx_subscription_id.present?,
      default_trail_notifier_days: AppConfig['show_trail_notifier_in_days'],
      subscription_url: current_account.subscription_url,
      manage_subscription_url: current_account.manage_subscription_url,
      trial_subscription_active: latest_trial_subscription&.status,
      trial_subscription_plan: latest_trial_subscription&.trial_plan,
      skip_validation_type: latest_trial_subscription&.skip_validation_type,
      not_editable_plan: (current_account.subscription_from_cache.not_editable_plan? || current_account.multi_account_msp_enabled?),
      has_credit_card: current_account.has_credit_card?,
      currency_symbol: Subscription::Currencies::Constants::CURRENCY_UNITS[current_account.currency_name]
    }

    if current_account.collaboration_enabled?
      collaboration = {
        collab_url: CollabConfig['collab_url'],
        rts_url: CollabConfig['rts_url'],
        socket_io_url: IrisNotificationsConfig['socketioUrl']
      }
      account[:collaboration] = collaboration
    end

    asset_attachment_properties = {
      is_attach_ci_visible: Helpdesk::TicketField.is_attach_ci_visible?(current_account),
      portal_ci_search_enabled: Helpdesk::TicketField.portal_ci_search_enabled?(current_account)
    }

    if current_account.subscription_from_cache.trial?
      account[:has_workflows_data] = current_account.workflows.exists?
      account[:has_changes_data] = visible_changes?
      account[:has_tickets_data] = visible_tickets.exists?
      account[:has_cmdb_applications_data] = current_account.cmdb_applications.exists?
      account[:has_problems_data] = current_account.problems.exists?
      account[:has_all_tickets_data] = current_account.tickets.exists?
      account[:has_all_changes_data] = current_account.itil_changes.exists?
      account[:has_all_releases_data] = current_account.releases.exists?
      account[:primary_workspace_ticket_id] = primary_workspace_ticket_id if current_account.personalized_onboarding? && primary_workspace_ticket_id
      account[:first_change_id] = current_account.itil_changes.visible.first.display_id if current_account.personalized_onboarding? && visible_changes?
    end

    extensions = current_account.whitelisted_attachment_extensions
    extensions << '' if current_account.allow_empty_extension?
    account[:attachment_extension_config] = {
      extensions: extensions,
      allow_empty_extension: current_account.allow_empty_extension?
    }

    account[:portal] = portal
    account[:portals_count] = current_account.portals.count
    if BaseRedis.get_key(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED).present?
      account[:portals] = account_portals_info
      account[:asset] = asset_attachment_properties if current_account.features_included?(FeatureConstants::CMDB)
      account[:hybrid_view] = current_account.hybrid_view?
      account[:analytics_enabled] = current_account.is_analytics_enabled?
      account[:iris_notification_url] = IrisNotificationsConfig['host']
    end
    account[:subscription] = subscription

    # current_account.installed_apps_from_cache.keys
    account[:installed_apps] = current_account.installed_apps_from_cache.each_with_object({}) { |(key, value), hash|
    if key.eql?(:dropbox)
      hash[:dropbox] = value.configs[:inputs]['app_key'] unless value.blank?
    elsif key.eql?(:box)
      hash[:box] = nil
    elsif key.eql?(:service_bot_slack)
      hash[:service_bot_slack] = value.configs
    elsif key.eql?(:zoom)
      hash[:zoom] = value.configs.except(:inputs)
    elsif key.eql?(:msteams)
      hash[:msteams] = WorkspaceStrategies::Helpers::ServiceBot.fetch(:msteams_input_config)
    elsif key.eql?(:service_bot_gchat)
      hash[:service_bot_gchat] = value.configs
    elsif INSTALLED_APPS_WITH_INPUT_CONFIGS.include?(key)
      hash[key] = value.configs[:inputs]
    end
    }
    account[:force_authn_for_public_url] = current_account.force_authn_for_public_url?
    # includes temp features also / should we consider merging flags also?
    account[:features] = current_account.feature_list_from_cache
    account[:features] << 'access_default_reports' if current_account.access_default_reports?
    account[:features] << 'view_roles_page' if current_account.view_roles_page?
    account[:features] << 'workflow' if current_account.workflow_feature_enabled?
    account[:ticket_sharing_configs] = current_account.account_additional_settings_from_cache.ticket_sharing_configs
    account[:temp_features] = current_account.account_additional_settings_from_cache.flags
    account[:workspaces] = WorkspaceBlueprint.render_as_hash(current_account.workspaces_from_cache, view: :private_api)
    account[:workspaces_ids_ordered] = current_account.workspaces_from_cache.order_by('position', 'asc').map(&:display_id)
    current_workspace_id = Workspace.current.try(:display_id) || cookies['current_workspace_id'].to_i
    account[:primary_workspace_template_type] = current_account.workspaces_from_cache.detect { |ws| ws.primary? }.try(:template_type_name)
    account[:current_workspace_id] = current_workspace_id
    account[:assignment_policy_enabled_workspaces] = Workspace.assignment_policy_enabled_workspaces.pluck(:display_id)
    account[:incident_enabled_workspaces] = Account.current.incident_enabled_workspaces.map { |ws| ws[:display_id] }
    account[:major_incident_enabled_workspaces] = Account.current.major_incident_enabled_workspaces.map { |ws| ws[:display_id] } if current_account.features_included?(:major_incident)
    account[:ams_enabled_workspaces] = Workspace.ams_enabled_workspaces.map { |ws| ws[:display_id] } if current_account.features_included?(:alert_management)
    # workspace_features is primarily for ember pages to check if monitoring tools / Alert mgmt and Status page exists
    # this and incident_enabled feature checks will be subsumed within the workspaces response (api/within bootstrap)
    account[:workspace_features] = fetch_workspace_features(current_workspace_id)
    account[:can_switch_account_mode] = !Account.current.multi_account_msp_enabled? && current_account.features_included?(:msp_enable) && !current_account.has_sandbox? && !current_account.is_sandbox? && !current_account.business_agent_type_addon? && !current_account.esm_cloud_type?
    account[:freddy_configs][:insights_admin_access] = current_user.privilege?(:admin_tasks) if current_account.freddy_insights_popup_enabled?
    account[:qualtrics] = begin
      qualtrics_config = AppConfig[:qualtrics] || {}
      {
        script_url: qualtrics_config[:script_url],
        qualtrics_container_id: qualtrics_config[:qualtrics_container_id]
      }
    end
    {
      bootstrap: account
    }
  end

  def bootstrap_user
    user_data = {
      agent: {
        user_id: current_user.id,
        user_name: current_user.name,
        user_email: current_user.email,
        avatar_url: current_user.avatar_url,
        show_nps_survey: show_nps_survey?,
        language: current_user.language.downcase,
        locale: current_user.language,
        time_zone: current_user.time_zone,
        time_format: current_user.time_format,
        privileges: current_user.abilities,
        scoped_privileges: current_user.scoped_abilities,
        has_active_freshid: current_user.active? && current_user.primary_email.verified?,
        signup_user_not_verified: current_user.active? && !current_user.primary_email.verified?,
        is_assumed_user: is_assumed_user?,
        preferences: current_user.preferences[:agent_preferences],
        is_admin: current_user.is_admin?,
        is_agent: current_user.agent?,
        has_default_dashboard: current_user.agent&.default_dashboard.present?,
        is_accessibility_user: false, # Removing accessibility preference for all agents in ember_dashboard.
        is_play_god: current_user.privilege?(:admin_tasks),
        is_business_agent: current_user.business_agent?,
        is_onboarding_initiator: current_user.onboarding_user?,
        is_offboarding_initiator: current_user.offboarding_user?,
        is_sys_admin_banner_enabled: sys_admin_banner_enabled?,
        workspace_ids: current_user.allowed_workspace_ids,
        is_ws_onboarding_enabled: current_user.privilege?(:admin_tasks) || (current_user.present? && current_user.user_roles.exists?(workspace_id: Workspace.current.try(:display_id), role_id: [Role.account_admin_role.id, Role.workspace_admin&.id])),
        is_signup_user: current_user.email == current_account.admin_email,
        is_reporting_manager: timesheet_approval_enabled? && current_user.is_reporting_manager?,
        copilot_sidebar_enabled_for_addon: current_user.copilot_sidebar_enabled_for_addon?,
        copilot_sidebar_enabled_for_exception: current_user.copilot_sidebar_enabled_for_exception?,
      },
      meta: {
        csrf_token: safe_send(:form_authenticity_token)
      }
    }

    add_wlm_specific_user_data(user_data)

    user_data[:agent].merge!({ rts_token: Ticket::Collaboration.new.acc_auth_token }) if current_account.collaboration_enabled?

    user_data[:agent].merge!({
                               firstname: current_user.first_name,
                               lastname: current_user.last_name,
                               user_email: current_user.email,
                               roles: current_user.roles.map(&:name),
                               survey_id: AppConfig[:freshsurvey][:survey_id],
                               survey_collector_id: AppConfig[:freshsurvey][:survey_collector_id],
                               user_created_at: current_user.created_at}) if show_nps_survey?

    user_data[:agent].merge!({ yir_video_url: year_in_review_hash['url'] }) if year_in_review_enabled?

    if current_user.requester_with_pm_access?
      user_data[:agent].merge!({
                                 privileged_groups: [],
                                 groups: [],
                                 scopes: [],
                                 unaccessible_secret_groups: [],
                                 groups_with_manage_ticket_privilege: []
                               })
    else
      user_data[:agent].merge!({
                                 privileged_groups: current_user.privilege_groups_from_cache_esm,
                                 groups: User.current.agent_groups.map(&:group_id),
                                 scopes: current_user.agent.get_scope.map { |_k, v| v.to_s },
                                 unaccessible_secret_groups: current_user.unaccessible_group_ids_to_user,
                                 groups_with_manage_ticket_privilege: current_user.privileged_groups(:manage_tickets)
                               })
    end
    user_data[:agent].merge!({
      privileged_workspaces: current_user.privileged_workspace_from_cache,
      permissible_scoped_modules: current_user.permissible_scoped_modules,
      unaccessible_workspace_ids: current_user.unaccessible_workspace_ids_to_user,
      esm_scopes: current_user.agent? ? current_user.agent.get_combined_scope.values.map(&:to_s) : [],
      is_ws_play_god: current_user.privilege?(:admin_tasks, nil, options: {account_level_access: true}) ||
                        current_user.privilege?(:manage_workspace, nil, options: {account_level_access: true})
    })
    user_data[:agent].merge!({ groups_and_scope_with_view_change_privilege: groups_and_scope_with_view_change_privilege })
    user_data[:agent].merge!(user_properties) if BaseRedis.get_key(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED).present?
    user_data[:agent][:is_insights_settings_enabled] = current_account.mee_insights_settings? ? current_user.manage_insights_settings? : false
    user_data
  end

  def ember_full_page?(path)
    return false if path&.starts_with?(MKP_REDIRECT_PATH)
    Ember::Constants::URL_PATH_CHECKER_FOR_FULL_PAGE.any? { |checker| checker.match?(path) }
  end

  def react_full_page?(path)
    React::Constants::URL_PATH_CHECKER_FOR_FULL_PAGE.any? { |checker| checker.match?(path) }
  end

  def vue_full_page?(path)
    Vue::Constants::URL_PATH_CHECKER_FOR_FULL_PAGE.any? { |checker| checker.match?(path) }
  end

  private

  def marketplace_logged_in_payload
    return unless current_user.agent

    agent_payload = current_user.agent.attributes.except('account_id').merge(current_user.as_json).merge(group_ids: current_user.agent.groups.map(&:id))
    user_hash = agent_payload['user']
    if user_hash.is_a?(Hash)
      user_hash = user_hash.merge(
        'iana_time_zone' => current_user.iana_time_zone,
        'theme_preference' => current_user.theme_preference
      )
      agent_payload = agent_payload.merge('user' => user_hash)
    end
    { agent: agent_payload }
  end

  def sys_admin_banner_enabled?
    timeline_raw = BaseRedis.get_key(Redis::RedisKeys::SYS_ADMIN_BANNER_TIMELINE)
    return false if timeline_raw.blank?

    timeline = JSON.parse(timeline_raw)
    from = Time.iso8601(timeline['from']).utc
    to = Time.iso8601(timeline['to']).utc
    now = ActiveSupport::TimeZone[current_user.time_zone].now.utc
    # Fetch excluded accounts from Redis List
    excluded_accounts = BaseRedis.lrange(Redis::RedisKeys::SYS_ADMIN_BANNER_EXCLUDED_ACCOUNTS, 0, -1).map(&:to_i)

    within_timeline = now.between?(from, to)
    not_excluded = !excluded_accounts.include?(Account.current.id)

    within_timeline && not_excluded
  end

  def timesheet_approval_enabled?
    BaseRedis.get_key(Redis::RedisKeys::TIMESHEET_APPROVAL_ENABLED).present?
  end

  def groups_and_scope_with_view_change_privilege
    @user_options ||= {}.tap do |user_opt|
      user_opt[:scope] = scope_with_view_change_privilege
      user_opt[:groups] = current_user.privileged_groups(:view_changes)
    end
  end

  def scope_with_view_change_privilege
    current_user.privileged_workspaces_groups_by_scope(:change, :view_changes)
  end

  def portal_preferences
    return current_portal.template.preferences unless current_portal.portal_designer? && current_portal.version_id
    current_portal.current_version.preferences
  end

  def show_nps_survey?
    ::BaseRedis.get_key(::Redis::RedisKeys::NPS_SURVEY_ENABLED).to_s.to_bool && !current_account.app_nps_qualtrics_ignore? &&
      current_user && current_user.created_at < 120.days.ago && current_user.primary_email.verified? &&
      current_account.subscription_from_cache.active? && current_account.is_analytics_enabled? &&
      privilege?(:view_admin) && privilege?(:admin_tasks)
  end

  def fetch_workspace_features(current_workspace_id)
    return [] unless current_workspace_id.nonzero?

    workspace = current_account.workspaces_from_cache_by_display_ids[current_workspace_id]
    [:alert_management, :status_page].keep_if do |feature|
      current_account.features_included?(feature) && workspace && Config.public_send(feature, workspace).present?
    end
  end

  def add_wlm_specific_user_data(user_data)
    return unless current_account.workload_management_enabled?
    business_calendar = current_user.business_calendar || Account.current.default_work_schedule.business_calendar
    user_data[:agent].merge!({ business_calendar: BusinessCalendarBlueprint.render_as_hash(business_calendar, { view: :workload }) })
  end

  def visible_tickets
    @visible_tickets ||= current_account.tickets.visible
  end

  def visible_changes?
    @visible_changes ||= current_account.itil_changes.visible.exists?
  end

  def primary_workspace_ticket_id
    @primary_workspace_ticket_id ||= visible_tickets.find_by(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)&.display_id
  end

  def list_auto_refresh_delay
    MemoizeUntil.day(:list_auto_refresh_delay) do
      delay = BaseRedis.get_key(Redis::RedisKeys::LIST_PAGE_AUTO_REFRESH_DELAY).to_i
      (delay > 0) ? delay : LIST_AUTO_REFRESH_DEFAULT_DELAY
    end
  end

  def user_properties
    details = extract_contact_fields
    details.merge!(additional_user_properties)
    details.merge!(user_scopes)
    # there is exsiting attribute called groups in the same endpoint but that contains CAP groups too and not as per mobile team expentation.
    details.merge!(user_groups_mappings)
    details.merge!(other_user_attributes)
    details.transform_keys!(&:to_sym)
  end

  def account_portals_info
    current_account.portals.each_with_object([]) { |portal, res| res.push({ id: portal.id, name: portal.name, portal_url: portal.portal_url }) }
  end

  def extract_contact_fields
    contact_fields = {}
    Account.current.contact_form.contact_fields_from_cache.each do |field|
      field_name = field.name
      # time_zone and time_format should be removed from the list and remove from the separate assigment, language need as downcase
      next if SKIP_USER_FIELDS.include?(field_name)

      contact_fields[field_name] = current_user.try(field_name)
    end
    contact_fields
  end

  def additional_user_properties
    user_properties = {}
    user_properties['can_see_all_tickets_from_associated_departments'] = current_user.department_head?
    user_properties['can_see_all_changes_from_associated_departments'] = current_user.change_department_head
    user_properties['original_avatar'] = current_user.original_avatar
    user_properties['medium_avatar'] = current_user.medium_avatar
    user_properties['role_ids'] = current_user.role_ids
    user_properties['roles_info'] = current_user.roles.each_with_object([]) { |roles, res| res.push({ id: roles.id, name: roles.name, default_role: roles.default }) }
    user_properties['department_ids'] = current_user.department_ids
    user_properties['reporting_manager_id'] = current_user.reporting_manager_id
    user_properties['workspace_ids'] = current_user.workspace_ids
    user_properties
  end

  def user_scopes
    details, scopes = {}, {}
    current_user.workspace_privileges.each do |workspace_privilege|
      scopes[workspace_privilege.workspace_id] = workspace_privilege.get_scope
    end
    details['agent_scopes'] = scopes
    details
  end

  def user_groups_mappings
    details = {}
    agent_group_mappings = current_user.groups.select(:workspace_id, :id)
    details['user_group_ids'] = agent_group_mappings.each_with_object({}) { |agent_group_mapping, user_group_id_hash| (user_group_id_hash[agent_group_mapping.workspace_id] ||= []).push(agent_group_mapping.id) }
    details
  end

  def other_user_attributes
    user_attributes = {}
    user_attributes['sa_generator_enabled'] = current_user.account.sa_generator_enabled?
    user_attributes['response_suggester_enabled'] = current_user.account.response_suggester_enabled?
    user_attributes['ticket_summary_enabled'] = current_user.account.ticket_summary_enabled?
    user_attributes['resolution_notes_enabled'] = current_user.account.ticket_resolution_notes_enabled?
    user_attributes['iris_jwt_token'] = current_user.iris_jwt_token
    user_attributes['attestation'] = (request.headers['jws-token'] && request.headers['HTTP_HOST']) ? verify_jwt_tokens(request.headers['jws-token'], request.headers['HTTP_HOST']) : {}
    user_attributes
  end

  def va_portal_mfe_registry_url
    version = BaseRedis.get_key(Redis::RedisKeys::VA_MFE_VERSION) || 'MFEV1'
    "#{VAOnPortalConfig[:freddy_agent][:registry_url]}?tag_name=#{itildesk_branch}&version=#{version}&q="
  end

  # rubocop:disable Cop/CopDisableFinder, Style/GlobalVars
  def itildesk_branch
    $itildesk_branch.to_s
  end
  # rubocop:enable Cop/CopDisableFinder, Style/GlobalVars
end
