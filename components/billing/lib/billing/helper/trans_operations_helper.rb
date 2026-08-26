# frozen_string_literal: true
module Billing::Helper::TransOperationsHelper
  private

  def perform_trans_operation(mod, event, old_subscription = nil, chargebee_content = nil)
    new_subscription = current_account.subscription
    mod_limit = trans_limit(mod, event, chargebee_content, old_subscription, new_subscription)
    current_count = mod_limit.present? ? (mod_limit * Metering::Constants::USAGE_RATE[mod][:trans_count_allowed]) : 0
    trans_count = total_trans(mod, event, current_count, old_subscription)
    update_trans_count(mod, :total_transaction, trans_count)
    update_trans_limit(mod, mod_limit, new_subscription) if event == :cancelled || event == :reactivated || event == :renewed
    return if same_plan?(old_subscription, new_subscription) && event != :renewed
    update_trans_count(mod, :used_transaction_count, 0)
  end

  def trans_limit(mod, event, chargebee_content, old_subscription, new_subscription)
    return 0 if event == :cancelled || event == :renewed
    mod_limit = transaction_limit(mod, chargebee_content, new_subscription, event, true)
    mod_limit -= transaction_limit(mod, chargebee_content, old_subscription, event) if old_subscription.present? and old_subscription.active?
    mod_limit
  end

  def transaction_limit(mod, content, subscription, event, current_sub = false)
    trans_limit = 0
    if content.present? and current_sub
      chargebee_content = content.dig(:invoice, :line_items)
      addon = chargebee_content.detect { |add_on| add_on[:entity_id] == addon_name(mod) } if chargebee_content.present?
      trans_limit = addon[:quantity].to_i if addon.present? && event == :invoice_generated
      trans_limit += get_trans_limit(subscription, mod)
      update_trans_limit(mod, trans_limit, subscription)
    else
      trans_limit = get_trans_limit(subscription, mod)
    end
    trans_limit
  end

  def total_trans(mod, event, current_count, old_subscription = nil)
    metering = ::Handler::MeteringHandler.new(mod, current_count)
    metering.remaining_trans_count(event, old_subscription)
  end

  def update_trans_count(mod, key, trans_count)
    usage = ::Handler::MeteringHandler.new(mod, trans_count)
    usage.update_trans_count(key)
  end

  def update_trans_limit(mod, quantity, subscription)
    trans_limit = subscription.transaction_limit&.symbolize_keys || {}
    trans_limit[mod] = quantity
    subscription.transaction_limit = trans_limit
    subscription.save
  end

  def get_trans_limit(subscription, mod)
    t_limit = subscription.transaction_limit&.symbolize_keys || {}
    t_limit[mod].present? ? t_limit[mod].to_i : 0
  end

  def same_plan?(old_subscription, new_subscription)
    old_subscription.present? && old_subscription.subscription_plan_id == new_subscription.subscription_plan_id && old_subscription.renewal_period == new_subscription.renewal_period && old_subscription.state == new_subscription.state
  end

  def addon_name(mod)
    Ubx::Constants::FEATURE_ADDON_CBNAME[mod]
  end
end
