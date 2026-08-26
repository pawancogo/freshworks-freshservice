# frozen_string_literal: true
class Billing::Events::SubscriptionCreated < Billing::Events::Base
  def pre_process
    @subscription_created = Billing::Events::SubscriptionChanged.new(content, options.merge({event: :created}))
    @subscription_created.pre_process
  end

  def execute
    @subscription_created.execute
  end

  def post_process
    @subscription_created.post_process
    Billing::Service::CustomerService.new.update_customer(current_account.id, {})
  end
end
