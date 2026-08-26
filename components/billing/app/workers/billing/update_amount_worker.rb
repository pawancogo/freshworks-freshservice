# frozen_string_literal: true
module Billing
  class UpdateAmountWorker < BaseWorker
    sidekiq_options queue: :ubx_update_amount

    def perform(args)
      response = Billing::Service::SubscriptionService.renewal_estimate
      return unless response || response.dig(:estimate)
      amount = response.dig(:estimate, :invoice_estimate, :total)
      amount_without_tax = response.dig(:estimate, :invoice_estimate, :sub_total)
      subscription.amount = (amount / 100.0).round.to_f
      subscription.amount_without_tax = (amount_without_tax / 100.0).round.to_f
      subscription.update_columns(
        amount: subscription.amount,
        additional_info: subscription.read_attribute(:additional_info)
      )
      SidekiqWorker.enqueue(UpdateCitadel, { action: :update_account, metadata: { mrr: subscription.cmrr } })
      Account.current.clear_subscription_from_cache
    end

    private

    def subscription
      Account.current.subscription
    end
  end
end
