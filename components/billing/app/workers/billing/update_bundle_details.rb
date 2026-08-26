# frozen_string_literal: true
module Billing
  class UpdateBundleDetails < BaseWorker
    sidekiq_options queue: :update_bundle,  retry: 3

    def perform(args)
      return unless bundle_and_subscription_present?
      Billing::Service::SubscriptionService.update_bundle_details(freshid_bundle_id)
      subscription.resync_bundle_id = true
      subscription.sneaky_save_and_clear_cache
    end

    private

    def subscription
      @subscription = Account.current.subscription
    end

    def bundle_and_subscription_present?
      Account.current.freshid_bundle_id.present? && subscription.ubx_subscription_id.present?
    end

    def freshid_bundle_id
      Account.current.freshid_bundle_id
    end
  end
end
