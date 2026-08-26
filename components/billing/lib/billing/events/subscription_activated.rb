# frozen_string_literal: true
class Billing::Events::SubscriptionActivated < Billing::Events::Base
  def pre_process
    @subscription_activated = Billing::Events::SubscriptionChanged.new(content, options.merge({event: :activated}))
    @subscription_activated.pre_process
  end

  def execute
    @subscription_activated.execute
  end

  def post_process
    @subscription_activated.post_process
  end
end
