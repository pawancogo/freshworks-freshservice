# frozen_string_literal: true

require_relative '../../spec_helper'

describe Billing::UpdateAmountWorker do

  before_all do
    @account = Account.first.make_current
  end

  it 'should update amount' do
    @account = Account.first.make_current
    @account.subscription.update({state: 'active'}) unless @account.subscription.active?
    amount = Faker::Number.number(digits: 3).to_i * 100
    estimate_response = {
      "estimate": {
        "created_at": 1658486334,
        "invoice_estimate": {
          "amount_due": 0,
          "amount_paid": 0,
          "credits_applied": 58800,
          "currency_code": 'USD',
          "customer_id": '447697390339211255_INT',
          "line_item_discounts": [],
          "line_item_taxes": [],
          "line_items": [
            {
              "amount": 58800,
              "customer_id": '447697390339211255_INT',
              "date_from": 1687244400,
              "date_to": 1718866800,
              "description": 'Freshservice - Growth Annual',
              "discount_amount": 0,
              "entity_id": 'growth_annual',
              "entity_type": 'plan',
              "id": 'li_169lsYTCJLdlsOqC',
              "is_taxed": false,
              "item_level_discount_amount": 0,
              "object": 'line_item',
              "pricing_model": 'per_unit',
              "quantity": 1,
              "subscription_id": '447697894430261861',
              "tax_amount": 0,
              "tax_exempt_reason": 'export',
              "unit_amount": 58800
            }
          ],
          "object": 'invoice_estimate',
          "price_type": 'tax_exclusive',
          "recurring": true,
          "round_off_amount": 0,
          "sub_total": amount,
          "taxes": [],
          "total": amount + 1000
        },
        "object": 'estimate',
        "subscription_estimate": {
          "currency_code": 'USD',
          "id": '447697894430261861',
          "next_billing_at": 1687244400,
          "object": 'subscription_estimate',
          "status": 'active'
        }
      }
    }
    expected_amount = (estimate_response.dig(:estimate, :invoice_estimate, :total) / 100.0).round.to_f
    expected_amount_without_tax = ( estimate_response.dig(:estimate, :invoice_estimate, :sub_total) / 100.0).round.to_f
    allow(Billing::Service::SubscriptionService).to receive(:renewal_estimate).and_return(estimate_response)
    # Inline mode would run UpdateCitadel, which calls Citadel::Client and requires real RSA keys.
    allow(SidekiqWorker).to receive(:enqueue).and_wrap_original do |original, worker_class, *rest|
      next if worker_class == UpdateCitadel
      original.call(worker_class, *rest)
    end
    Sidekiq::Testing.inline! do
      Billing::UpdateAmountWorker.new.perform({})
    end
    expect(@account.subscription.amount).to be_eql(expected_amount)
    expect(@account.subscription.amount_without_tax).to be_eql(expected_amount_without_tax)
  end

end
