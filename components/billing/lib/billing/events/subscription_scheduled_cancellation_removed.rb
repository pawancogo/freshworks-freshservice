# frozen_string_literal: true
class Billing::Events::SubscriptionScheduledCancellationRemoved < Billing::Events::Base
  def execute
    current_account.destroy_scheduled_subscription(false, SUBSCRIPTION_CANCELLATION, true)
  end

  def post_process
    subscription.non_renewing = false
    subscription.sneaky_save_and_clear_cache
  end
end
