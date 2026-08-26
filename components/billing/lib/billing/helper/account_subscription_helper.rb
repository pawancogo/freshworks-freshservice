# frozen_string_literal: true
module Billing::Helper::AccountSubscriptionHelper
  def subscription_url
    "https://#{organisation&.domain}/subscriptions/#{subscription_from_cache.ubx_subscription_id}/details"
  end

  def manage_subscription_url
    "https://#{organisation&.domain}/subscriptions/#{subscription_from_cache.ubx_subscription_id}/checkout"
  end

  def plan_has_feature?(p_name, f_name)
    # for future usage flatten PLANS_AND_FEATURES constant & perform check
    p_features = Account::PLANS_AND_FEATURES[p_name][:features]
    return true if p_features.include?(f_name)
    # If not present in current plan,check for inherited plans
    inherited_plans = Account::PLANS_AND_FEATURES[p_name][:inherits]
    if inherited_plans.present?
      inherited_plans.each do |inherited_plan|
        return true if plan_has_feature?(inherited_plan, f_name)
      end
    end
    false
  end

  def permissible_plan?(f_name)
    plan_id = Subscription.fetch_by_account_id(id).subscription_plan_id
    plan_name = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN.key(plan_id)
    plan_has_feature?(plan_name, f_name)
  end

  def active?
    !subscription_from_cache.suspended?
  end

  def plan_name
    subscription.subscription_plan.canon_name
  end

  def chargebee_plan
    "#{plan_name}_#{::Billing::Subscription::BILLING_PERIOD[subscription.renewal_period]}"
  end

  def display_name
    subscription.subscription_plan.display_name
  end

  def needs_payment_info?
    if new_record?
      AppConfig['require_payment_info_for_trials'] && @plan && @plan.amount.to_f + @plan.setup_amount.to_f > 0
    end
  end

  def ubx_enabled_for_signup?
    !sandbox_account? && !im_sandbox? && !Thread.current[:account_clone]
  end

  def unified_billing_enabled?
    subscription_from_cache.unified_billing_enabled
  end

  [:enable, :disable].each do |elem|
    # Cancellation banner handled in sub_changes_scheduled key.
    [:downgrade_request, :sub_changes_scheduled].each do |key|
      define_method("#{elem}_#{key}_banner") do
        additional_settings = account_additional_settings_from_cache.additional_settings
        additional_settings = (elem == :enable) ? additional_settings.merge({ "#{key}": true }) : additional_settings.except(key)
        account_additional_settings.update(additional_settings: additional_settings)
      end
    end
  end

  [:downgrade, :cancellation, :subscription_changes].each do |elem|
    define_method("#{elem}_request") do
      subscription_config = ::Config.scheduled_subscription_config
      return ((subscription_config && subscription_config[:request_type].eql?(elem.to_s)) ? subscription_config : nil)
    end
  end

  def remove_scheduled_subscription
    Billing::Service::SubscriptionService.remove_scheduled_change_or_cancellation
  end

  # Above similar code will be cleaned up post UBX migration and handled cancellation too.
  def create_subscription_change_request(config)
    return false unless active?
    ::Config.scheduled_subscription = config
    enable_sub_changes_scheduled_banner
    mail_type = (config[:request_type] == 'subscription_changes') ? config[:request_type] : 'account_cancellation'
    SubscriptionNotifier.send_with_sidekiq("#{mail_type}_scheduled", self, config) if Rails.env.production? || Rails.env.staging?
    true
  end

  def destroy_scheduled_subscription(has_scheduled_changes = false, request_type = :subscription_changes, send_mail = true, status = 'active')
    return if has_scheduled_changes || !(send("#{request_type}_request"))
    ::Config.destroy_scheduled_subscription!
    disable_sub_changes_scheduled_banner
    mail_type = (request_type == Ubx::Constants::SUBSCRIPTION_CANCELLATION) ? 'scheduled_cancellation' : 'subscription_scheduled_changes'
    SubscriptionNotifier.send_with_sidekiq("#{mail_type}_removed", self) if send_mail && (Rails.env.production? || Rails.env.staging?)
    Account.current.remove_subscription_cancel_revertible_key && Account.current.remove_scheduled_cancellation_removal_key if status != Billing::Constants::NON_RENEWING
    true
  end

  def downgrade_count_mismatch(cloud_change_helper = {})
    mismatches = []
    return mismatches unless (config = subscription_change_config)
    config[:cloud_change_helper] = cloud_change_helper
    entities = [:agent, :asset, :project]
    entities << Ubx::Constants::BUSINESS_AGENT if allowed_to_add_esm_addon? || cloud_change_helper[:cb_ba_addon_plan]
    entities.each do |entity|
      mismatches << entity if send("#{entity}_downgrade_count_mismatch", config)
    end
    mismatches
  end

  def subscription_change_config
    subscription_changes_request
  end

  def plan_change_dump
    return {} unless subscription_change_config
    Billing::Helper::CloudTypeChangeHelper.new(subscription, subscription_change_config.dig(:subscription_plan_id)).hash_dump
  end

  def agent_downgrade_count_mismatch(config)
    existing_count = config[:cloud_change_helper][:esm_to_itsm] ? config[:cloud_change_helper][:agent_limit] : full_time_agents.count
    config[:agent_limit] < existing_count
  end

  def business_agents_downgrade_count_mismatch(config)
    esm_to_itsm = config[:cloud_change_helper][:esm_to_itsm]
    existing_ba_count = esm_to_itsm ? config[:cloud_change_helper][:business_agents] : business_agent_count
    config_ba_count = (esm_cloud_type? && !esm_to_itsm) ? config[:agents].to_i : config[:business_agents].to_i
    config_ba_count < existing_ba_count if config[:business_agents]
  end

  def asset_downgrade_count_mismatch(config)
    from_bucket, to_bucket = [total_assets, config[:asset_size]]
    (from_bucket.nil? && !to_bucket.nil?) || (to_bucket && (from_bucket > to_bucket))
  end

  def project_downgrade_count_mismatch(config)
    config[:requester_pm_total_licenses].to_i < subscription.issued_requester_pm_licenses && SubscriptionPlan::FR_PROJECT_PLANS.key?(config[:subscription_plan_id])
  end

  def downgrade_with_business_agent_addon?
    return false unless (config = subscription_change_config)
    business_agents_downgrade_count_mismatch(config)
  end

  def esm_to_itsm_downgrade_request_content(content, mismatches, cloud_change_helper, type = 'email') # type should be "email" or "banner"
    return content if mismatches.empty?
    config = subscription_change_config
    result = mismatches & [:agent, :business_agents]
    mismatch_type = (result.count > 1) ? 'it_and_ba_agents' : (result.pop).to_s
    old_content_key = (type == 'email') ? (mismatch_type + '_count') : mismatch_type
    new_agents_content = I18n.t("js_translations.downgrade_policy.esm_to_itsm.#{mismatch_type}_count", agent_count: config[:agent_limit], business_agent_count: config[:business_agents])
    old_agents_content = I18n.t("js_translations.downgrade_policy.esm_to_itsm.#{old_content_key}", agent_count: cloud_change_helper[:agent_limit], business_agent_count: cloud_change_helper[:business_agents])
    content += (' ' + I18n.t("js_translations.downgrade_policy.esm_to_itsm.excess_agents_info_#{type}", new_agents_content: new_agents_content, old_agents_content: old_agents_content))
    content + (' ' + I18n.t('js_translations.downgrade_policy.esm_to_itsm.learn_more', link: I18n.t('essentials_plan.plan_switch_learn_more_url')))
  end

  def set_subscription_cancel_revertible_key
    BaseRedis.set_key(Itil::RedisKeys::SUBSCRIPTION_CANCEL_REVERTIBLE % {account_id: Account.current.id}, true)
  end

  def subscription_cancel_revertible_key_exists?
    BaseRedis.key_exists?(Itil::RedisKeys::SUBSCRIPTION_CANCEL_REVERTIBLE % {account_id: Account.current.id})
  end

  def remove_subscription_cancel_revertible_key
    BaseRedis.remove_key(Itil::RedisKeys::SUBSCRIPTION_CANCEL_REVERTIBLE % {account_id: Account.current.id})
  end

  def set_scheduled_cancellation_removal_key
    BaseRedis.set_key(Itil::RedisKeys::REMOVE_SCHEDULED_SUBSCRIPTION_CANCEL % {account_id: Account.current.id}, true)
  end

  def scheduled_cancellation_removal_key_exists?
    BaseRedis.key_exists?(Itil::RedisKeys::REMOVE_SCHEDULED_SUBSCRIPTION_CANCEL % {account_id: Account.current.id})
  end

  def remove_scheduled_cancellation_removal_key
    BaseRedis.remove_key(Itil::RedisKeys::REMOVE_SCHEDULED_SUBSCRIPTION_CANCEL % {account_id: Account.current.id})
  end

  # Subscription Trial Related Methods
  def business_agent_addon_trial_allowed?
    return @business_agent_addon_trial_allowed if defined? @business_agent_addon_trial_allowed
    @business_agent_addon_trial_allowed = (User.current && User.current.privilege?(:manage_account)) && Billing::Handler::Entities::BusinessAgent.eligible_for_trial_addon?
  end

  def addon_trial_enabled?(addon_billing_id)
    trial_addons_from_cache.any? { |a| a.billing_addon_id&.to_s == addon_billing_id }
  end

  def business_agent_addon_trial_feature_enabled?
    @business_agent_addon_trial_feature_enabled ||= features_included?(:business_agent_addon_trial)
  end
end
