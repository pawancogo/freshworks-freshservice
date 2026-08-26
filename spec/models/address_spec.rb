# frozen_string_literal: true
require 'spec_helper'

describe Address do
  it 'Should update Subscription Address without first name' do
    address_info = (Subscription::ADDRESS_INFO - [:first_name]).each_with_object({}) { |attr, hash| hash[attr] = Faker::Lorem.characters(number: 5) }
    subscription = @account.subscription
    subscription.build_billing_address(address_info)
    expect(subscription.save).to eq(true)
  end
end
