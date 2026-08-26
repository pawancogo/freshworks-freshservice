# frozen_string_literal: true
class Billing::Events::PaymentSucceeded < Billing::Events::Base
  def execute
    subscription.subscription_payments.create(payment_info)
  end

  private

  def payment_info
    {
      amount: calculate_amount(transaction_amount),
      transaction_id: transaction_id,
      misc: recurring_invoice?,
      meta_info: build_meta_info
    }
  end

  def transaction_id
    content.dig(:transaction, :id_at_gateway)
  end

  def transaction_amount
    content.dig(:transaction, :amount)
  end

  def invoice
    @invoice ||= content.dig(:invoice)
  end

  def recurring_invoice?
    invoice[:recurring] ? Billing::Constants::INVOICE_TYPES[:recurring] : Billing::Constants::INVOICE_TYPES[:non_recurring]
  end

  def build_meta_info
    meta_info = Billing::Constants::META_INFO.each_with_object({}) { |(k, v), h| h[k] = subscription.send(v);  }
    meta_info.merge({ description: invoice.dig(:line_items, 0, :description), amount_without_tax: calculate_amount(invoice[:sub_total]) })
  end
end
