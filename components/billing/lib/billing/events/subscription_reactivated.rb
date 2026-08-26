# frozen_string_literal: true
class Billing::Events::SubscriptionReactivated < Billing::Events::Base
  def pre_process
    @subscription_reactivated = Billing::Events::SubscriptionChanged.new(content, options.merge({event: :reactivated}))
    @subscription_reactivated.pre_process
  end

  def execute
    @subscription_reactivated.execute
  end

  def post_process
    @subscription_reactivated.post_process
  end
end
