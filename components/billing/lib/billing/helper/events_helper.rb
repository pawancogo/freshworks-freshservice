# frozen_string_literal: true
module Billing::Helper::EventsHelper
  include Billing::Constants

  private

  def applicable_env?
    Rails.env.production? || Rails.env.staging?
  end

  def calculate_amount(amount)
    ((amount.to_f / 100.0).round.to_f * subscription.currency_exchange_rate.to_f)
  end

  def subscription_info(subscription, customer)
    return if subscription.nil?
    {}.tap do |attrs|
      attrs[:renewal_period] = billing_period(subscription[:plan_id])
      attrs[:agent_limit] = subscription[:plan_quantity]
      attrs[:state] = subscription_state(subscription, customer)
      attrs[:next_renewal_at] = next_billing(subscription)
      attrs[:asset_size] = Itil::AssetPlan.total_asset_size(construct_asset_addons(subscription[:addons]), plan_version(subscription[:plan_id]))
    end
  end

  def construct_asset_addons(addons)
    asset_addons_arr = []
    addons.each { |addon|  asset_addons_arr << { id: addon[:id], quantity: addon[:quantity] } if addon[:id].match?(/_packet_/) }
    asset_addons_arr
  end

  def plan_version(subscription_plan_id)
    SubscriptionPlan::SUBSCRIPTION_PLANS_VERSION_BY_NAME[get_plan_id_without_billing_cycle(subscription_plan_id).to_sym]
  end

  def plan_info(plan)
    {
      subscription_plan: plan,
      day_pass_amount: plan.day_pass_amount,
      free_agents: plan.free_agents
    }
  end

  def subscription_plan(plan_id)
    SubscriptionPlan.find_by(id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[get_plan_id_without_billing_cycle(plan_id).to_sym])
  end

  def get_plan_id_without_billing_cycle(plan_id)
    Billing::Subscription.helpkit_plan[plan_id]
  end

  def billing_period(plan_code)
    Billing::Subscription.billing_cycle[plan_code]
  end

  def subscription_state(subscription, customer)
    status = subscription[:status]
    case status
    when ACTIVE then (customer[:card_status] == NO_CARD && subscription[:plan_id].start_with?("sprout_")) ? FREE : ACTIVE
    when IN_TRIAL then TRIAL
    when CANCELLED then SUSPENDED
    else # when status == NON_RENEWING
      current_account.subscription.state if status == NON_RENEWING
    end
  end

  def next_billing(subscription)
    (renewal_date = subscription[:current_term_end]) ? Time.at(renewal_date).to_datetime.utc : Time.at(subscription[:trial_end]).to_datetime.utc
  end

  def set_payment_preference(cf_reseller)
    current_account.account_additional_settings.set_payment_preference(cf_reseller)
  end

  # @return CBV2 plan_id to FS plan_id format. Returns the same plan_id if it doesn't match CB2.0 patterns.
  # Eg: businessteam_pro_monthly -> businessteampro_monthly, enterprise_monthly -> enterprise_monthly
  def cbv2_to_fs_plan_id(plan_id)
    subs_plan_id_parts = plan_id.split('_')
    billing_cycle = ( subs_plan_id_parts.last == Ubx::Constants::HALFREARLYB_ILLING_PERIOD[0] ) ? Ubx::Constants::HALFREARLYB_ILLING_PERIOD[1] : subs_plan_id_parts.last
    if plan_id.start_with?('freshservice')
      "#{subs_plan_id_parts[1]}_#{billing_cycle}"
    elsif Ubx::Constants::PRODUCT_NAME.include?(subs_plan_id_parts[0])
      "#{subs_plan_id_parts[0]}#{subs_plan_id_parts[1]}_#{billing_cycle}"
    else
      plan_id
    end
  end
end
