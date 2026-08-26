# frozen_string_literal: true

require_relative '../../../spec_helper'

describe Billing::Events::SubscriptionScheduledCancellationRemoved do

  let(:cancellation_removed) { Billing::Events::SubscriptionScheduledCancellationRemoved }

  it 'should remove cancellation request config if there is existing cancellation request' do
    #  create dummy cancellation config
    config_hash = { name: Faker::Name.name, email: Faker::Internet.email, request_type: 'cancellation' } # not doing anything with this, so faking it
    @account.create_subscription_change_request(config_hash)

    cancellation_removed.new(ubx_subscription_object, {}).execute

    @account.cancellation_request.should_not be_present
  end

  it 'should update non_renewing to false' do
    #  create dummy cancellation config
    @account.subscription.non_renewing = true
    config_hash = { name: Faker::Name.name, email: Faker::Internet.email, request_type: 'cancellation' } # not doing anything with this, so faking it
    @account.create_subscription_change_request(config_hash)
    cancellation_removed.new(ubx_subscription_object, {}).post_process
    Account.current.subscription.non_renewing.should be false
  end
end
