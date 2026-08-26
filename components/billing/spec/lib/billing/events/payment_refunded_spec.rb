# frozen_string_literal: true

require_relative '../../../spec_helper'

describe Billing::Events::PaymentRefunded do

  let(:payment_refunded) { Billing::Events::PaymentRefunded }

  it 'update subscription payments in negative in db' do
    params = transaction_params({ amount: 10000 })
    payment_refunded.new(params, {}).execute
    assert(@account.subscription_payments.last.amount == -(10000 / 100))
  end
end
