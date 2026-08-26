# frozen_string_literal: true
module Billing::BillingHelper
  include Billing::Constants
  include AccountCancelMethods

  private

  def account_id
    begin
      if INVOICE_EVENTS.include?(params[:event_type])
        params[:content][:invoice][:customer_id]
      else
        params[:content][:customer][:id]
      end
    rescue => e
      raise(e, "Cannot parse account_id from params for event: #{params[:event_type]}")
    end
  end

  def handle_payment_banner?
    ALL_INVOICE_EVENTS.include?(params[:event_type]) && !skip_payment_banner?
  end

  def handle_payment_banner
    return if non_recurring? #Handle events only for recurring invoices
    if enable_payment_banner? && !payment_banner_enabled?
      enable_payment_banner
    elsif disable_payment_banner? && payment_banner_enabled?
      disable_payment_banner
    end
  end

  def non_recurring?
    (params[:content][:invoice] && !params[:content][:invoice][:recurring])
  end

  def payment_banner_enabled?
    additional_settings = account_additional_settings
    additional_settings[:pmt_banner_enabled] if additional_settings
  end

  def enable_payment_banner?
    !invoice_invalidated? && params[:content][:invoice][:status] == PAYMENT_DUE
  end

  def disable_payment_banner?
    (invoice_invalidated? || invoice_satisfied?)
  end

  def update_account_additional_settings(additional_settings)
    @account.account_additional_settings.update_attribute(:additional_settings, additional_settings)
  end

  def enable_payment_banner
    additional_settings = account_additional_settings.merge({pmt_banner_enabled: true, invoice_due_date: params[:occurred_at], auto_collection: @billing_data.customer.auto_collection })
    update_account_additional_settings(additional_settings)
  end

  def disable_payment_banner
    additional_settings = account_additional_settings.except(:pmt_banner_enabled, :invoice_due_date)
    update_account_additional_settings(additional_settings)
  end

  def update_auto_collection_info
    update_account_additional_settings(account_additional_settings.merge({auto_collection: @billing_data.customer.auto_collection}))
  end

  def invoice_invalidated?
    %w(subscription_cancelled invoice_deleted).include?(params[:event_type])
  end

  def invoice_satisfied?
    [PAID, VOIDED].include?(params[:content][:invoice][:status])
  end

  def account_additional_settings
    @account.account_additional_settings_from_cache.additional_settings
  end

  def skip_payment_banner?
    @billing_data.customer.meta_data[:skip_payment_banner] if @billing_data.customer.meta_data
  end

  # attributes = {billing_cycle:, agent_limit:, asset_size, subscription_plan_id:, :requester_pm_total_licenses, :saas_user_limit}
  def create_subscription_schedule(account, attributes)
    subscription = account.subscription
    subscription.attributes = attributes.slice(:billing_cycle, :agent_limit)

    if attributes.key?(:asset_size) # compute the correct asset pack from subscription config in DB
      subscription.asset_size = (attributes[:asset_size].nil? || attributes[:asset_size].zero?) ? attributes[:asset_size] : (attributes[:asset_size] - subscription.free_assets)
      @asset_addons = nil # reset the asset_addons that is set after subscription save
    end

    # set the project licenses count
    subscription.requester_pm_total_licenses = attributes[:requester_pm_total_licenses].to_i
    subscription.saas_user_limit = attributes[:saas_user_limit].to_i

    plan = SubscriptionPlan.find_by(id: attributes[:subscription_plan_id])
    subscription.plan = plan
    addons = subscription.applicable_addons(account.addons, plan)

    Billing::ItilSubscription.new.update_subscription(subscription, false, addons, true)
  end

  def create_churn_ticket
    return if TRIAL.eql?(@account.subscription.state)
    begin
      cancel_reason = @billing_data.subscription.cancel_reason
      body = {request_type: "#{cancel_reason ? 'Auto' : 'Manual'} Cancellation",
              reason_name: "#{cancel_reason ? 'Auto' : 'Manual'} Cancellation via Chargebee",
              name: @billing_data.customer.first_name,
              email: @account.contact_info.dig(:email),
              phone_number: @account.contact_info.try(:phone),
              reason_text: cancel_reason&.humanize}
      create_fd_churn_ticket(body)
    rescue => e
      NewRelic::Agent.notice_error(e, {description: "Error while creating Churn ticket in Freshdesk for account: [#{@account.id}]"})
    end
  end

  def subscription_state(subscription, customer)
    status = subscription.status

    case
    when (customer.auto_collection.eql?(OFFLINE) and status.eql?(ACTIVE))
      ACTIVE
    when status.eql?(IN_TRIAL)
      TRIAL
    when (status.eql?(ACTIVE) and customer.card_status.eql?(NO_CARD) and subscription.plan_id.start_with?("sprout_"))
      FREE
    when status.eql?(ACTIVE)
      ACTIVE
    when (status.eql?(CANCELLED))
      SUSPENDED
    when status == NON_RENEWING
      Account.current.subscription.state
    end
  end

  def subscription_state_ubx(subscription)
    status = subscription[:status]
    case
    when status.eql?(IN_TRIAL)
      return TRIAL
    when (status.eql?(ACTIVE) and subscription[:plan_id].start_with?('sprout_'))
      return FREE
    when status.eql?(ACTIVE)
      return ACTIVE
    when status.eql?(CANCELLED)
      return SUSPENDED
      # when status == NON_RENEWING
      # return Account.current.subscription.state
    end
    Account.current.subscription.state
  end

  def activate_shard_mapping(account_id)
    shard_mapping = ShardMapping.find(account_id)
    shard_mapping.status = ShardMapping::STATUS_CODE[:ok]
    shard_mapping.save
  end

  def reset_subscription_state(account)
    subscription = account.subscription
    state = TRIAL
    unless account.is_sandbox? || account.cloned_account?
      subscription_obj = Billing::Service::SubscriptionService.retrieve_subscription.deep_symbolize_keys
      # subscription_state_ubx(subscription_obj[:subscription], subscription_obj[:customer])
      state = subscription_state_ubx(subscription_obj[:subscription])
    end
    subscription.state = state
    subscription.save
  end

  def process_day_pass_purchase(passes_count, result = { status: 'success' })
    result = validate_passes_count(passes_count, result)
    if result[:status] == 'success'
      Account.current.day_pass_config.successful_purchase(passes_count, nil, :freshops)
    else
      failure_message = (result[:status] == 'error') ? 'At least 1 day pass should be added' : "More than #{MAX_DAY_PASSES} day passes cannot be added at a time"
      Account.current.day_pass_config.failed_purchase(passes_count, nil, :freshops, StandardError.new(failure_message))
    end
    result
  end

  def validate_passes_count(passes_count, result)
    if passes_count < 1
      { status: 'error' }
    elsif passes_count > 500
      { status: 'notice' }
    else
      result
    end
  end
end