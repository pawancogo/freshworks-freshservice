# frozen_string_literal: true

require_relative '../../../spec_helper'

describe Billing::Events::CardUpdated do

  let(:card_updated) { Billing::Events::CardUpdated }

  def cb_card_params
    {
      card: {
        status: "valid",
        gateway: "braintree",
        gateway_account_id: "gw_2shLHbOPQ3C7C2YaQ",
        first_name: "Test",
        last_name: "Account",
        iin: "411111",
        last4: "1111",
        card_type: "visa",
        funding_type: "credit",
        expiry_month: 12,
        expiry_year: DateTime.now.year,
        issuing_country: "Unknown",
        billing_addr1: "address1",
        billing_addr2: "22222",
        billing_city: "Chennai",
        billing_state_code: "TN",
        billing_state: "Tamil Nadu",
        billing_country: "IN",
        billing_zip: "600001",
        created_at: 1651141042,
        updated_at: 1651141042,
        resource_version: 1651141042533,
        object: "card",
        masked_number: "************1111",
        customer_id: "1651140571",
        payment_source_id: "pm_AzyzllT4IFXtaYxK"
      }
    }
  end

  it 'should add card' do
    subscription = @account.subscription
    subscription.clear_billing_info
    subscription.save
    params = cb_card_params
    expect(card_updated.new(params, {}).execute).to be(true)
    subscription.reload
    expect(subscription.card_number).to be_eql(params.dig(:card, :masked_number))
    expect(subscription.card_expiration).to be_eql( "#{'%02d' % params.dig(:card, :expiry_month)}-#{params.dig(:card, :expiry_year)}")
  end
end
