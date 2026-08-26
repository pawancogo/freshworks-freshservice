# frozen_string_literal: true
class Billing::Events::SubscriptionChanged < Billing::Events::Base
  include Billing::Helper::TransOperationsHelper
  def pre_process
    @old_asset_limit = current_account.asset_limit
    @existing_addons = current_account.addons.to_a.dup
  end

  def execute
    @subscription_data[:non_renewing] = non_renewing?
    subscription.attributes = @subscription_data.merge(plan_info(subscription_plan(content.dig(:subscription, :plan_id)))).except(:agent_limit, :asset_size)
    subscription.clear_saas_info_key('trialed_saas_management') unless SubscriptionPlan::SAAS_MANAGEMENT_PLANS[subscription.plan_id]
    subscription.skip_entity_limit_validation = true
    subscription.ubx_subscription_id = content.dig(:subscription, :id)
    subscription.set_billing_params(content.dig(:subscription, :currency_code))
    subscription.customer_id = content.dig(:customer, :id) unless subscription.customer_id == content.dig(:customer, :id)
    # subscription.set_cloud_type(cb_cloud_type) if cloud_change_helper.esm_to_itsm?
    subscription.unified_billing_enabled = options[:unified_billing_enabled]
    subscription.set_contract_end_date(content.dig(:subscription, :contract_term, :contract_end))
    subscription.save!
  end

  def post_process
    update_auto_collection
    handle_scheduled_requests
    SidekiqWorker.enqueue(Billing::ResyncWorker, { subscription: content[:subscription], old_subscription: Psych.dump(@old_subscription), amount_changed: sub_change_event?, event_type: subscription_event_type }) if !cancelled?
    current_account.active_trial_subscription.update_try_higher_plan(try_higher_plan?) if current_account.active_trial_subscription.present?
    set_payment_preference(content.dig(:subscription, :cf_reseller))
    migration_status = content.dig(:subscription, :cf_migration_status)
    clear_vendor_id_from_cache if migration_status&.casecmp(Ubx::Constants::MIGRATION_STATUS)&.zero?
    perform_trans_operation(:orchestration, subscription_event_type, @old_subscription, content) if current_account.workflow_orchestration?
  end

  def adhoc_event_optional_args
    {sandbox: {operation: Ubx::Constants::SUB_CHANGES_SCHEDULED_REMOVED, changed_quantity: nil, subscription_changed: true}}
  end

  private

  def handle_scheduled_requests
    subscription_config = ::Config.scheduled_subscription_config
    return if subscription_config.nil? || scheduled_changes? || non_renewing?
    ::Config.destroy_scheduled_subscription!
    current_account.disable_sub_changes_scheduled_banner
  end

  def non_renewing?
    content.dig(:subscription, :status) == Billing::Constants::NON_RENEWING
  end

  def cb_cloud_type
    cloud_change_helper.cb_cloud_type
  end

  def cloud_change_helper
    @cloud_change_helper ||= Billing::Helper::CloudTypeChangeHelper.new(@old_subscription, content.dig(:subscription, :plan_id))
  end

  def update_auto_collection
    additional_settings = current_account.account_additional_settings
    additional_settings.update_additional_settings({auto_collection: content.dig(:customer, :auto_collection)}) if additional_settings[:auto_collection] != content.dig(:customer, :auto_collection)
  end

  def subscription_event_type
    options[:event] || :changed
  end

  def cancelled?
    subscription_event_type.to_s == Billing::Constants::CANCELLED
  end

  def scheduled_changes?
    content.dig(:subscription, :has_scheduled_changes)
  end

  def try_higher_plan?
    options.fetch(:try_higher_plan, true)
  end

  def sub_change_event?
    subscription_event_type == :changed && !Rails.env.test?
  end

  def clear_vendor_id_from_cache
    current_account.clear_ubx_vendor_id_from_cache
  end
end
