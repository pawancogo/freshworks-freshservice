class Account::DowngradeRequestValidator < BaseWorker

  include Billing::BillingHelper 

  sidekiq_options :queue => :downgrade_validator

  def perform args
    @account = Account.current
    @subscription = @account.subscription

    return unless (@config = @account.downgrade_request)

    validate_downgrade_config

    if @reschedule
      # Send a notification to Dev about correction & show banner
      subscription_attributes = @config.slice(:billing_cycle, :agent_limit, :asset_size, :subscription_plan_id, :requester_pm_total_licenses, :saas_user_limit)
      create_subscription_schedule(@account, subscription_attributes)
      ::Config.scheduled_subscription = @config
    end

  end

  private

  def validate_downgrade_config
    agent_limit_exceeded?
    asset_limit_exceeded?
    project_licenses_limit_exceeded?
  end

  def agent_limit_exceeded?
    agents_count = @account.full_time_agents.count
    @config[:agent_limit], @reschedule = [agents_count, true] if @config[:agent_limit] < agents_count
  end

  def asset_limit_exceeded?
    return if @config[:asset_size].nil?
    total_assets = @subscription.total_assets || @subscription.total_managed_assets

    if @config[:asset_size] < total_assets.to_i
      plan_version = SubscriptionPlan::SUBSCRIPTION_PLANS_VERSION_BY_ID[@config[:subscription_plan_id]]
      asset_packet, qty = Itil::AssetPlan.max_threshold(total_assets, @subscription.free_assets, plan_version)
      @config[:asset_size] = case asset_packet
                              when "unlimited"
                                nil
                              when 0 || @subscription.free_assets # Choosing None packet or moving to Blossom plan
                              else # 
                                (asset_packet.to_i * qty.to_i) + @subscription.free_assets
                              end
      # Remove asset config for Blossom plan
      @config[:asset_size] = 0 if  SubscriptionPlan::NON_ASSET_PLANS.keys.include?(@config[:subscription_plan_id])
      @reschedule = true
    end
  end

  def project_licenses_limit_exceeded?
    issued_project_licenses = @subscription.issued_requester_pm_licenses
    subscription_error = SubscriptionPlan::FR_PROJECT_PLANS.key?(@config[:subscription_plan_id]) && issued_project_licenses > @config[:requester_pm_total_licenses].to_i
    @config[:requester_pm_total_licenses], @reschedule = [issued_project_licenses, true] if subscription_error
  end
end
