# frozen_string_literal: true

require_relative '../../../spec_helper'

describe Billing::Events::CardDeleted do

  it 'should delete the card' do
    #  Adding Card before deleting
    Billing::Events::CardAdded.new({ card: { masked_number: "************1111", expiry_month: 12, expiry_year: DateTime.now.year, } }, {}).execute

    expect(Billing::Events::CardDeleted.new({}, {}).execute).to be(true)
    expect(@account.subscription.card_number).to be(nil)
    expect(@account.subscription.card_expiration).to be(nil)
  end
end
