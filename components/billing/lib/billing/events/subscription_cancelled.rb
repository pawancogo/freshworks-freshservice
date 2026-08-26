# frozen_string_literal: true
class Billing::Events::SubscriptionCancelled < Billing::Events::Base
  include Billing::Helper::TransOperationsHelper
  include AccountCancelMethods

  def pre_process
    @subscription_cancelled = Billing::Events::SubscriptionChanged.new(content, options.merge({event: Billing::Constants::CANCELLED.to_sym, try_higher_plan: false}))
    @subscription_cancelled.pre_process
  end

  def execute
    @subscription_cancelled.execute
  end

  def post_process
    @subscription_cancelled.post_process
  end
end
