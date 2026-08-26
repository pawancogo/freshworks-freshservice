# frozen_string_literal: true
module Saas
  class SubscriptionActions

  include DropFeatureDataMethods

  FEATURES = [ :customer_slas, :customer_olas, :business_hours,
    :multiple_emails, :css_customization, :custom_roles,
    :dynamic_content, :multi_language, :mailbox , :multi_timezone, :itil_modules, :scheduler,
    :msp_enable, :contract, :priority_matrix,
    :dynamic_sections, :project, :service_catalog, :gamification, :round_robin,
    :freshrelease, :team_dashboard, :business_object, :workload_management
  ]

  DATA_RETENTION_FEATURES = [:project, :itil_modules, :custom_roles, :contract, :layout_customization, :css_customization,
    :freshvisuals, :employee_onboarding, :cab_meeting, :solution_approvals, :business_rules, :alert_management,
    :purchase_order, :business_object, :saas_app_management, :saas_app_management_trial, :kbase_multilingual, :oncall_scheduling, :service_awareness, :workload_management, :status_page, :offboarding, :major_incident, :devops_platform, :journeys, :route_iq, :subflows, :loop_blocks].freeze

  WLM_PLANS = %i[pro enterprise]

  # Plan-based ITAM selectable feature seeding (cmdb/purchase_order vs contract)
  ITAM_FEATURE_PLANS = {
    cmdb: %i[growth pro enterprise],
    purchase_order: %i[growth pro enterprise],
    contract: %i[pro enterprise]
  }.freeze

  def change_plan(account, old_subscription, existing_addons, options = { new_subscription: Account.current.plan_name })
    old_subscription_name = get_subscription_name(account, old_subscription) # Update old_subscription_name with THP plan name if THP is active and plan is changed
    update_features(account, old_subscription_name, existing_addons, options)
  end

  def rollback_trial_plan(account, old_subscription, existing_addons, options = { new_subscription: nil })
    update_features(account, old_subscription, existing_addons, options)
  end

  private

    def update_features(account, old_subscription_name, existing_addons, options)
      begin
        Thread.current["plan_change_#{account.id}"] = true # set plan change progress for account
        new_feature_array = construct_feature_list(options[:new_subscription], account.addons)

        existing_ft = construct_feature_list(old_subscription_name, existing_addons) # Get all features (addon inclusive) in old plan

        # project and fr_project keys have been removed from Account::PLANS_AND_FEATURES
        # project management has to be handled separately
        # Getting frozen array in some cases hence duping the array
        new_features = new_feature_array.deep_dup
        if SubscriptionPlan::PM_PLANS.include?(old_subscription_name)
          case
          when account.features_included?(:project)
            existing_ft.push(:project)
          when account.features_included?(:fr_project)
            existing_ft.push(:fr_project)
          end
        end

        existing_ft = (account.feature_list_from_cache & existing_ft)

        if existing_ft.include?(:project) && account_in_skip_list?(account.id)
          new_features.push(:project)
        else
          (account.add_new_gen_pm ? new_features.push(:fr_project) : new_features.push(:project)) if SubscriptionPlan::PM_PLANS.include?(options[:new_subscription])
        end
        handle_employee_onboarding_for_old_accounts(account, existing_ft, new_features, options)
        handle_chat_agent_studio_on_plan_change(account, existing_ft, new_features, options)
        handle_itam_features(account, existing_ft, new_features, account.addons, options)
        handle_route_iq_for_downgrade(account, existing_ft, options)
        handle_skill_based_routing_for_downgrade(account, existing_ft, options)
        new_features = new_features - [:custom_domain, :custom_ssl]
        process_plan_change(account, existing_ft, new_features, options)
        handle_special_cases(account,  options)
      rescue Exception => e
        error_message = "Error occurred during plan change from #{options[:new_subscription]} to #{old_subscription_name}
          for Account ID: #{account.id} Error: #{e}\nMessage: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}"
        NewRelic::Agent.notice_error(e, {description: error_message})
        Rails.logger.error(error_message)
        raise e
      ensure
        Thread.current["plan_change_#{account.id}"] = nil # unset plan change for account once complete
        enqueue_freshvisual_config_job(account)
      end
    end

    def account_in_skip_list?(account_id)
      new_gen_pm_skip_list = JSON.parse(BaseRedis.get_key(Itil::RedisKeys::NEW_GEN_PM_SKIP_LIST)) rescue []
      fr_api_users_list = JSON.parse(BaseRedis.get_key(Itil::RedisKeys::FR_API_USERS_LIST)) rescue []
      fr_native_accounts_list = JSON.parse(BaseRedis.get_key(Itil::RedisKeys::FR_NATIVE_ACCOUNTS_LIST)) rescue []
      new_gen_pm_skip_list.include?(account_id) || fr_api_users_list.include?(account_id) || fr_native_accounts_list.include?(account_id)
    end

    def process_plan_change(account, existing_ft, new_features, options = {})
      begin
        features_to_remove = existing_ft - new_features # remove those not supported in new plan
        Rails.logger.info("Subscription action: features_to_remove: #{features_to_remove}")
        account.remove_features(features_to_remove)

        account.reload # Reload account for updated feature cache
        features_to_add = new_features - account.feature_list_from_cache
        Rails.logger.info("Subscription action: features_to_add: #{features_to_add}")
        account.add_features(features_to_add, options[:new_subscription]) # add those not supported in old plan
        features_to_remove = features_to_remove - [:saas_app_management_trial] if account.features.saas_app_management? # if actual feature is enabled, avoid dropping trial data.
        drop_feature_data(account, features_to_remove)  # Handles data retention inline
        SidekiqWorker.enqueue(Subscription::SandboxSync, {features_to_add: features_to_add}) if BaseRedis.sorted_key_exists('V3_PLAN_MIGRATION', account.id) && account.has_sandbox? && features_to_add.present?
      rescue => e
        Rails.logger.info("Subscription action: Exception in process_plan_change: #{e} #{e.message} #{e.backtrace}")
        NewRelic::Agent.notice_error(e, {description: "Subscription action: Exception in process_plan_change: account_id: #{account.id} #{e.message}"})
        raise e
      end
    end

    def handle_special_cases(account, options = {})
      Dashboard::Features::WidgetDeletionMethods.new(:gamification).enqueue_to_make_inactive if !account.features?(:gamification) && account.custom_dashboard_enabled?
      Dashboard::Features::WidgetDeletionMethods.new(:round_robin).enqueue_to_make_inactive  if !account.features?(:round_robin) && account.custom_dashboard_enabled?

      # Check selectable feature is enabled for Current Plan and not enabled by default
      new_plan_name = options[:new_subscription] || account.plan_name
      create_selectable_feature(account, new_plan_name)
      temp_flags = enable_temporary_features(new_plan_name)
      account.append_flags(temp_flags) && account.account_additional_settings.save if temp_flags.present?
    end

    def create_selectable_feature(account, plan_name)
      Account::SELECTABLE_FEATURES.each { |key, value| account.features.public_send(key).create  if !value && Erm.enabled_for_plan?(key, plan_name, false) }
    end

    def enable_temporary_features(plan_name)
      Erm.config.temporary_features.each_with_object([]) { |(temp_flag, _value), flags| flags.push(temp_flag) if _value['owners'].exclude?(:freshanalytics) && Erm.enabled_for_plan?(temp_flag, plan_name, false) }
    end

    def construct_feature_list(subscription_plan, subscription_addons = [], include_plan = true)
      f_list = SubscriptionPlan.get_plan_features(subscription_plan, include_plan)
      f_list |= subscription_addons.collect { |addon| addon.features }.flatten.compact
      dep_parents = (Account::DEPENDANT_FEATURES.keys & f_list)
      dep_parents.each do |dep_parent|
        f_list |= Account::DEPENDANT_FEATURES[dep_parent]
      end
      f_list
    end

    def drop_feature_data(account, removed_features)
      # account.sync_freshvisuals_config? will be true only for accounts for which we shouldn't delete analytics data
      (removed_features & DATA_RETENTION_FEATURES).each { |feature| account.set_data_drop_key(feature) unless feature.eql?(:freshvisuals) && account.sync_freshvisuals_config? }
      (FEATURES & removed_features).each do |feature_id|
        send(%(drop_#{feature_id}_data), account)
      end
    end

    def enqueue_freshvisual_config_job(account)
      SidekiqWorker.enqueue_at(10.seconds.from_now, Reports::FreshvisualConfigWorker, {account_id: account.id}) and return if account.sync_freshvisuals_config?
      SidekiqWorker.enqueue_at(10.seconds.from_now, Reports::FreshvisualConfigWorker, {account_id: account.id, legacy_report_included: true}) and return if account.features_included?(:freshvisuals)
    end

  def get_subscription_name(account, old_subscription)
    trial_subscription = account.active_trial_subscription
    return SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN.invert[trial_subscription.trial_plan] if trial_subscription.present? && plan_changed?(old_subscription.plan_canon_name, account.plan_name) # If only addons changed, no impact on THP
    return old_subscription.plan_canon_name
  end

  def plan_changed?(old_subscription, new_subscription)
    return old_subscription != new_subscription
  end

  # Temporary fix for RouteIQ downgrade until the feature is directly mapped to the plans
  def handle_route_iq_for_downgrade(account, existing_ft, options)
    return if !account.route_iq_enabled? || SubscriptionPlan::ROUTE_IQ_PLANS.include?(options[:new_subscription])
    existing_ft << :route_iq
  end

  def handle_skill_based_routing_for_downgrade(account, existing_ft, options)
    return if !account.skill_based_routing_enabled? || SubscriptionPlan::SKILL_BASED_ROUTING_PLAN.include?(options[:new_subscription])
    existing_ft << :skill_based_routing
  end

  def handle_employee_onboarding_for_old_accounts(account, existing_ft, new_features, options)
    # 1. all existing accounts with employee_onboarding will continue to have employee_onboarding unless they move to starter plan.
    # 2. all accounts that do not have employee_onboarding in the current plan will not have employee_onboarding feature in the new plan.
    if options[:new_subscription] == :starter
      existing_ft << :employee_onboarding if account.features_included?(:employee_onboarding)
    elsif account.features_included?(:employee_onboarding)
      new_features << :employee_onboarding unless new_features.include?(:employee_onboarding)
    else
      new_features.delete(:employee_onboarding)
    end

  end

  def handle_chat_agent_studio_on_plan_change(account, existing_ft, new_features, options)
    return unless BaseRedis.key_exists?(Itil::RedisKeys::CHAT_AGENT_STUDIO_PLAN_CHANGE)
    # when plan is changed to growth or pro, add the chat ai agent feature
    # when plan is changed to other plans, remove the chat ai agent feature
    if options[:new_subscription] == :growth || options[:new_subscription] == :pro || options[:new_subscription] == :businessteampro
      new_features << :chat_ai_agent
    else
      new_features.delete(:chat_ai_agent) if new_features.include?(:chat_ai_agent)
    end
  end

  def handle_itam_features(account, existing_ft, new_features, addons, options)
    # TODO: Need to handle this in more generic way, with multi plan selection
    if Account.current.itam_powered_from_device42?
      plan_name = itim_plan_name(account, addons, options)
      existing_ft.replace(existing_ft | Account::ALL_ITIM_FEATURES)
      new_features.replace(new_features | construct_feature_list(plan_name, [], false)) if plan_name.present?
      Rails.logger.info("handle_itam_features: existing_ft: #{existing_ft} new_features:  #{new_features}")
      # Add the selectable features here if required in future
    else
      existing_ft.replace(existing_ft | Account::ITAM_SELECTABLE_FEATURES.keys)
      plan = options[:new_subscription]
      itam_to_add = Account::ITAM_SELECTABLE_FEATURES.select do |key, value|
        !value && ITAM_FEATURE_PLANS[key]&.include?(plan.to_sym)
      end.keys
      new_features.replace(new_features | itam_to_add)
      Rails.logger.info("handle_itam_features old itam: existing_ft: #{existing_ft} new_features:  #{new_features}")
    end
  end

  def itim_plan_name(account, addons, options)
    Rails.logger.info("itim_plan_name options[:new_subscription]: #{options[:new_subscription]}")
    itim_plans = SubscriptionPlan::SUBSCRIPTION_ITIM_PLAN_BY_ITIM_ADDON_ID
    matched_addon = addons.find do |addon|
      itim_plans.key?(addon.name)
    end
    Rails.logger.info("itim_plan_name matched_addon: #{matched_addon}")
    if matched_addon
      plan_name = itim_plans[matched_addon.name]
    elsif(::Subscription.itim_plan?(options[:new_subscription]))
      Rails.logger.info("itim_plan_name  account.subscription_from_cache.active?: #{account.subscription_from_cache.active?}")
      plan_name = account.subscription_from_cache.active? ? :it_infra_mgmt_growth : :it_infra_mgmt_enterprise
    end
    Rails.logger.info("itim_plan_name: plan_name: #{plan_name}")
    plan_name
  end
  end
end
