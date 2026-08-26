# frozen_string_literal: true
class Billing::Events::SubscriptionScheduledChangesRemoved < Billing::Events::Base
  def execute
    current_account.destroy_scheduled_subscription(content.dig(:subscription, :has_scheduled_changes))
  end

  def adhoc_event_optional_args
    {sandbox: {operation: Ubx::Constants::SUB_CHANGES_SCHEDULED_REMOVED, changed_quantity: nil, subscription_changed: false}}
  end
end
