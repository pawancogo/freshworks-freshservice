# frozen_string_literal: true
require_relative '../../../spec_helper'

describe Billing::Events::SubscriptionActivated do
  include UsersHelper
  include Metering::Constants
  before_all do
    @account = Account.first
    @account.features.workflow_orchestration.create
    @account.features.fr_project.create
  end

  before(:each) do
    @account.make_current
  end

  it "should activate subscription" do
    @account.subscription.state = "suspended"
    @account.subscription.sneaky_save_and_clear_cache
    plan_name = "enterprise"
    plan = SubscriptionPlan.find_by(name: plan_name)
    type = "subscription_activated"
    content = ubx_subscription_object
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    @account.subscription.state.should eql "active"
    @account.subscription.subscription_plan_id.should eql plan.id
  end

  it "should update subscription as non_renewing" do
    @account.subscription.state = "suspended"
    @account.subscription.sneaky_save_and_clear_cache
    type = "subscription_activated"
    content = ubx_subscription_object
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    @account.subscription.non_renewing.should be false
  end

  it "should update subscription as reseller" do
    @account.subscription.state = "suspended"
    @account.subscription.sneaky_save_and_clear_cache
    type = "subscription_activated"
    content = ubx_subscription_object({cf_reseller: "Yes"})
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    event_handler.post_process
    key = Redis::RedisKeys.multi_key(:total_transaction, @account.id, "orchestration")
    count = BaseRedis.get_key(key)&.to_i
    expect(count).to eq(20000)
    @account.account_additional_settings.additional_settings[:paid_by_reseller].should be true
    @account.subscription.transaction_limit['orchestration'].should eql(0)
  end

  it "should update subscription for downgrade as growth plan reseller" do
    @account.subscription.state = "suspended"
    @account.subscription.sneaky_save_and_clear_cache
    type = "subscription_activated"
    content = ubx_subscription_object({cf_reseller: "Yes"})
    content[:subscription][:plan_id] = 'growth_monthly'
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    event_handler.post_process
    key = Redis::RedisKeys.multi_key(:total_transaction, @account.id, "orchestration")
    count = BaseRedis.get_key(key)&.to_i
    expect(count).to eq(2000)
    @account.account_additional_settings.additional_settings[:paid_by_reseller].should be true
  end

  it "should update subscription for downgrade as Pro plan reseller" do
    @account.subscription.state = "suspended"
    @account.subscription.sneaky_save_and_clear_cache
    type = "subscription_activated"
    content = ubx_subscription_object({cf_reseller: "Yes"})
    content[:subscription][:plan_id] = 'pro_monthly'
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    event_handler.post_process
    key = Redis::RedisKeys.multi_key(:total_transaction, @account.id, "orchestration")
    count = BaseRedis.get_key(key)&.to_i
    expect(count).to eq(5000)
    @account.account_additional_settings.additional_settings[:paid_by_reseller].should be true
  end

  it "should update subscription for downgrade as Pro plan and auto_collection should update on changes in auto_collection" do
    @account.account_additional_settings.update_additional_settings({auto_collection: Billing::Constants::OFFLINE})
    @account.subscription.state = "suspended"
    @account.subscription.sneaky_save_and_clear_cache
    type = "subscription_activated"
    content = ubx_subscription_object({cf_reseller: "Yes"})
    content[:subscription][:plan_id] = 'pro_monthly'
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    event_handler.post_process
    key = Redis::RedisKeys.multi_key(:total_transaction, @account.id, "orchestration")
    count = BaseRedis.get_key(key)&.to_i
    expect(count).to eq(5000)
    expect(@account.account_additional_settings.additional_settings[:auto_collection]).to eq(content.dig(:customer, :auto_collection))
    @account.account_additional_settings.additional_settings[:paid_by_reseller].should be true
  end
end
