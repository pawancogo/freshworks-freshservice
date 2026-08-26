# frozen_string_literal: true
class Billing::Events::SubscriptionRenewalReminder < Billing::Events::Base
  def execute
    return unless (subscription_config = ::Config.scheduled_subscription_config)
    SubscriptionNotifier.send_with_sidekiq("subscription_change_request_reminder", current_account, subscription_config) if subscription_config[:request_type] == Ubx::Constants::SUBSCRIPTION_CHANGES
  end
end
