# frozen_string_literal: true
class Billing::Events::PaymentRefunded < Billing::Events::Base
  def execute
    subscription.subscription_payments.create( amount: -(content.dig(:transaction, :amount) / 100))
  end
end
