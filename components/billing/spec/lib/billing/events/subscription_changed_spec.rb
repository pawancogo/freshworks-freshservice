# frozen_string_literal: true

require_relative '../../../spec_helper'

describe Billing::Events::SubscriptionChanged do

  include Billing::Helper::EventsHelper

  let(:subscription_changed) { Billing::Events::SubscriptionChanged }

  before_all do
    @account.make_current
  end

  let(:asset_pack) { Itil::AssetPlan.where(name: '500 Packet V3') }

  it 'should update asset plan when new asset plan added' do
    itil_subscription = @account.itil_subscription
    itil_subscription.asset_limit = 600
    itil_subscription.save!
    plan = SubscriptionPlan.find_by(name: 'Enterprise')
    subscription = @account.subscription
    subscription.subscription_plan = plan
    subscription.state = 'active'
    subscription.subscription_asset_plans.new({asset_plan_id: asset_pack.first.id, quantity: 2})
    subscription.save!
    content = ubx_subscription_object({ plan_id: 'pro_monthly'})
    event = subscription_changed.new(content, {})
    event.pre_process
    event.execute
    event.post_process
    expect(subscription.errors.messages).to be_empty
  end

  it 'should update subscription and removed scheduled changes' do
    subscription = @account.subscription
    subscription.state = 'active'
    subscription.save!
    plan = SubscriptionPlan.find_by(name: 'Enterprise')
    @account.create_subscription_change_request({subscription_plan_id: subscription.subscription_plan_id, asset_count: 0, request_type: 'subscription_changes'})
    subscription.subscription_plan = plan
    expect(::Config.scheduled_subscription_config).to be_present
    allow_any_instance_of(Subscription).to receive(:sandbox).and_return(2)
    allow_any_instance_of(Account).to receive(:allowed_to_add_esm_addon?).and_return(true)
    allow_any_instance_of(Account).to receive(:addons_from_cache).and_return({sandbox: {id: 'sandbox', quantity: 1, unit_price: 200}})
    @account.subscription.addons = [Subscription::Addon.find_by(name: "Sandbox")]
    @account.subscription.save
    content = ubx_subscription_object({ plan_id: 'pro_monthly'})
    event = subscription_changed.new(content, {type: :SUBSCRIPTION_CHANGED})
    expect(Billing::Handler::Addons::Sandbox).to receive(:call)
    event.pre_process
    event.execute
    event.post_process
    event.adhoc_event_callback
    expect(::Config.scheduled_subscription_config).to be_nil
    expect(subscription.errors.messages).to be_empty
  end

  it 'should return true to update the ubx amount' do
    subscription = @account.subscription
    subscription.state = 'active'
    subscription.save!
    allow(Rails.env).to receive(:test?).and_return(false)
    content = ubx_subscription_object({ plan_id: 'pro_monthly'})
    event = subscription_changed.new(content, {})
    Sidekiq::Worker.clear_all
    event.post_process
    expect(subscription.errors.messages).to be_empty
  end

  it 'should removed scheduled config if there is no scheduled event' do
    subscription = @account.subscription
    subscription.state = 'active'
    subscription.save!
    allow(Rails.env).to receive(:test?).and_return(false)
    @account.create_subscription_change_request({subscription_plan_id: subscription.subscription_plan_id, asset_count: 0, request_type: 'subscription_changes'})
    content = ubx_subscription_object({ plan_id: 'pro_monthly'})
    event = subscription_changed.new(content, {})
    event.post_process
    expect(::Config.scheduled_subscription).to be_eql(nil)
  end

  it 'should return removed scheduled config if there is no scheduled event' do
    subscription = @account.subscription
    subscription.state = 'active'
    subscription.save!
    @account.create_subscription_change_request({subscription_plan_id: subscription.subscription_plan_id, asset_count: 0, request_type: 'subscription_changes'})
    content = ubx_subscription_object({ plan_id: 'pro_monthly', has_scheduled_changes: true})
    event = subscription_changed.new(content, {})
    event.post_process
    expect(::Config.scheduled_subscription.config).to eql({subscription_plan_id: 14, asset_count: 0, request_type: 'subscription_changes'})
  end

  it 'should set contract_end_date on subscription change if the contract_end_date is passed.' do
    content = ubx_subscription_object({ plan_id: 'pro_monthly', contract_end: Time.now.to_i + 2.years.to_i})
    event = subscription_changed.new(content, {})
    event.execute
    expect(@account.subscription.reload.contract_end_date).to eq(Time.at(content.dig(:subscription, :contract_term, :contract_end)).to_datetime.utc)
  end

  it 'should not set contract_end_date on subscription change if the contract_end_date is not passed.' do
    subscription = @account.subscription
    subscription.contract_end_date = nil
    subscription.save(validate: false)
    content = ubx_subscription_object({ plan_id: 'pro_monthly', has_scheduled_changes: true, contract_end: nil })
    event = subscription_changed.new(content, {})
    event.execute
    expect(@account.subscription.reload.contract_end_date).to be_nil
  end

  it 'should try higher plan on subscription changed' do
    subscription = @account.subscription
    subscription.subscription_plan_id = 14
    subscription.state = 'trial'
    subscription.save(validate: false)
    @account.trial_subscriptions.create!({ends_at: Time.now.utc + 1.day, trial_plan: @account.subscription.reload.subscription_plan_id, status: 1, actor_id: @account.users.first.id, from_plan: subscription.subscription_plan_id})
    content = ubx_subscription_object({ plan_id: 'enterprise_monthly', status: 'non_renewing'})
    event = subscription_changed.new(content, {})
    event.post_process
    expect(@account.trial_subscriptions.first.result).to be(3)
  end

  it 'should clear vendor ID cache when cf_migration_status is Completed' do
    subscription = @account.subscription
    subscription.state = 'active'
    subscription.save!
    @account.make_current
    content = ubx_subscription_object({ plan_id: 'pro_monthly' })
    content[:subscription][:cf_migration_status] = 'Completed'
    event = subscription_changed.new(content, {})
    allow(event).to receive(:current_account).and_return(@account)
    expect(@account).to receive(:clear_ubx_vendor_id_from_cache)
    event.post_process
  end

  it 'should clear vendor ID cache when cf_migration_status is completed (lowercase)' do
    subscription = @account.subscription
    subscription.state = 'active'
    subscription.save!
    @account.make_current
    content = ubx_subscription_object({ plan_id: 'pro_monthly' })
    content[:subscription][:cf_migration_status] = 'completed'
    event = subscription_changed.new(content, {})
    allow(event).to receive(:current_account).and_return(@account)
    expect(@account).to receive(:clear_ubx_vendor_id_from_cache)
    event.post_process
  end

  it 'should clear vendor ID cache when cf_migration_status is COMPLETED (uppercase)' do
    subscription = @account.subscription
    subscription.state = 'active'
    subscription.save!
    @account.make_current
    content = ubx_subscription_object({ plan_id: 'pro_monthly' })
    content[:subscription][:cf_migration_status] = 'COMPLETED'
    event = subscription_changed.new(content, {})
    allow(event).to receive(:current_account).and_return(@account)
    expect(@account).to receive(:clear_ubx_vendor_id_from_cache)
    event.post_process
  end

  it 'should not clear vendor ID cache when cf_migration_status is not Completed' do
    subscription = @account.subscription
    subscription.state = 'active'
    subscription.save!
    content = ubx_subscription_object({ plan_id: 'pro_monthly' })
    content[:subscription][:cf_migration_status] = 'In Progress'
    event = subscription_changed.new(content, {})
    expect(@account).not_to receive(:clear_ubx_vendor_id_from_cache)
    event.post_process
  end

  it 'should not clear vendor ID cache when cf_migration_status is nil' do
    subscription = @account.subscription
    subscription.state = 'active'
    subscription.save!
    content = ubx_subscription_object({ plan_id: 'pro_monthly' })
    content[:subscription][:cf_migration_status] = nil
    event = subscription_changed.new(content, {})
    expect(@account).not_to receive(:clear_ubx_vendor_id_from_cache)
    event.post_process
  end

  it 'should not clear vendor ID cache when cf_migration_status is missing' do
    subscription = @account.subscription
    subscription.state = 'active'
    subscription.save!
    content = ubx_subscription_object({ plan_id: 'pro_monthly' })
    content[:subscription].delete(:cf_migration_status)
    event = subscription_changed.new(content, {})
    expect(@account).not_to receive(:clear_ubx_vendor_id_from_cache)
    event.post_process
  end
end
