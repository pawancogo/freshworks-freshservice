# frozen_string_literal: true

require_relative '../../../spec_helper'

describe Billing::Events::PaymentSucceeded do

  let(:payment_refunded) { Billing::Events::PaymentSucceeded }

  def round_off_amount(amount)
    ((amount.to_f / 100.0).round.to_f * @account.subscription.currency_exchange_rate.to_f)
  end

  it 'update subscription payments in db after payment succeeded' do
    params = transaction_params({ amount: 12345 }).merge(invoice_params)
    payment_refunded.new(params, {}).execute
    payment = @account.subscription_payments.last

    assert(payment.amount == round_off_amount(12345))

    #  Verifying transaction ID
    assert(payment.transaction_id == params.dig(:transaction, :id_at_gateway))

    #  Verifying recurring invoice
    assert(payment.misc == Billing::Constants::INVOICE_TYPES[:recurring].to_bool)

    #  Verifying amount without tax
    assert(payment.meta_info[:amount_without_tax] == round_off_amount(params[:invoice][:sub_total]))
  end
end
