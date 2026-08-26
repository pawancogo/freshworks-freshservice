# frozen_string_literal: true
require 'spec_helper'

describe CmdbFeature do

  before(:each) do
    @account.features.cmdb.destroy
    @account.clear_account_features_cache
    @account.reload
  end

  it 'should enqueue application static data push on cmdb feature creation' do
    allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
    Sidekiq::Testing.fake! do
      expect(SidekiqWorker).to receive(:enqueue_at).with(anything, Central::SyncWorker, { account_id: Account.current.id, model: :application_static_property, pipeline: 'central', meta: 'analytics' }).once
      @account.features.cmdb.create
    end
  end

  context '#post_trigger_signup_callbacks' do
  end

  context '# asset pricing' do

    before(:each) do
      @account.features.cmdb.create
      @ci = @account.config_items.create({ ci_type_id: Cmdb::CiType.hardware.id, name: Faker::Lorem.characters(number: 30) })
      @account.reload
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:non_asset_plan?).and_return(true)
    end

    after(:each) do
      RequestStore.store[:discovery_author] = nil
    end

    it 'should move assets to unmanaged when feature is dropped based on new pricing' do
      @account.enable_itam_asset_pricing_v2!
      @account.features.cmdb.destroy
      expect(@ci.reload.disabled).to eq(true)
    end

  end
end
