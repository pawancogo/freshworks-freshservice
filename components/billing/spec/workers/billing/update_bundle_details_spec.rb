# frozen_string_literal: true
require_relative '../../spec_helper'

describe Billing::UpdateBundleDetails do

  it 'should update bundle in UBX' do
    @account = Account.first.make_current
    stub_ubx_call(200,  {'success': true})
    @account.freshid_bundle_id = Faker::Number.number(digits: 5)
    @account.organisation = Organisation.create(org_uid: Faker::Number.number(digits: 12),  name: Faker::Name.name , domain: Faker::Internet.domain_name)
    @account.save
    @account.subscription.update({state: 'active', ubx_subscription_id: Faker::Number.number(digits: 5)})
    Sidekiq::Testing.inline! do
      Billing::UpdateBundleDetails.new.perform({})
    end
    expect(@account.subscription.resync_bundle_id).to be_eql(true)
  ensure
    Account.reset_current
  end

  it 'should not update bundle in UBX' do
    @account = Account.first.make_current
    @account.freshid_bundle_id = nil
    @account.save
    Sidekiq::Testing.inline! do
      Billing::UpdateBundleDetails.new.perform({})
    end
    expect(@account.subscription.resync_bundle_id).to be_eql(nil)
  ensure
    Account.reset_current
  end

end
