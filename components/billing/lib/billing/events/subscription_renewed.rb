# frozen_string_literal: true
class Billing::Events::SubscriptionRenewed < Billing::Events::Base
  def pre_process
    @subscription_renewed = Billing::Events::SubscriptionChanged.new(content, options.merge({event: :renewed}))
    @subscription_renewed.pre_process
  end

  def execute
    @subscription_renewed.execute
  end

  def post_process
    @subscription_renewed.post_process
  end

  def adhoc_event_optional_args
    {connector_app_tasks: {operation: :renewed}, esignature: {operation: :renewed}}
  end
end
