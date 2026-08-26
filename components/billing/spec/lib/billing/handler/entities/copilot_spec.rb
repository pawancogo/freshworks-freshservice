# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Entities::Copilot do

  context 'Feature not present' do
    it 'Should return empty values if the subscription is non copiolot plan' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:freddy_copilot).and_return(false)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::Copilot.new(params: params).perform
      assert_equal response, copilot_entity_response
    end

    it 'Should populate error if the subscription is copiolot plan' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:custom_translations).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:freddy_copilot).and_return(true)
      params = ubx_subscription_object[:subscription]
      copilot_handler = Billing::Handler::Entities::Copilot.new(params: params.merge(plan_quantity: 10, plan_id: 'freddy_copilot_freshservice_usd_monthly'), existing_addons: [], options: {})
      copilot_handler.instance_variable_set(:@db_copilot_licenses, 10)
      response = copilot_handler.populate_errors
      assert_equal response, ('10 Copilot Agents')
    end
  end

  context 'Without Addon in CB' do
    it 'Should return empty values if db count == 0' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:freddy_copilot).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::Copilot).to receive(:db_copilot_licenses).and_return(0)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::Copilot.new(params: params).perform
      assert_equal response, copilot_entity_response
    end

    it 'Should return empty result and resync false if cb copilot monthly addon is 0' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:freddy_copilot).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::Copilot).to receive(:db_copilot_licenses).and_return(10)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::Copilot.new(params: params).perform
      assert_equal response, copilot_entity_response.merge({result: [], resync: false})
    end

    it 'Should return empty result and resync false if cb copilot yearly addon is 0' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:freddy_copilot).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::Copilot).to receive(:db_copilot_licenses).and_return(12)
      allow_any_instance_of(Subscription).to receive(:renewal_period).and_return(12)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::Copilot.new(params: params).perform
      assert_equal response, copilot_entity_response.merge({result: [], resync: false})
    end
  end

  context 'With Addon in CB' do
    it 'Should return configured addon if db count < subscribed count' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:freddy_copilot).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::Copilot).to receive(:db_copilot_licenses).and_return(2)
      addon = {id: "freddy_copilot_freshservice_usd_monthly", quantity: 10, unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::Copilot.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, copilot_entity_response.merge({result: [addon]})
    end

    it 'Should return copilot_pack with unit price if the subscription if the db count > subscribed account' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:freddy_copilot).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::Copilot).to receive(:db_copilot_licenses).and_return(20)
      addon = {id: "freddy_copilot_freshservice_usd_monthly", quantity: 2,  unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::Copilot.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, copilot_entity_response.merge({result: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 20, unit_price: 200}], resync: true})
    end

    it 'Should return copilot with yearly pack unit price if the subscription if the db count > subscribed account' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:freddy_copilot).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::Copilot).to receive(:db_copilot_licenses).and_return(20)
      addon = {id: "freddy_copilot_freshservice_usd_yearly", quantity: 2,  unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::Copilot.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, copilot_entity_response.merge({result: [{id: "freddy_copilot_freshservice_usd_yearly", quantity: 20, unit_price: 200}], resync: true})
    end

    it 'Should return copilot_pack without unit price if the subscription if the db count > subscribed account' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:freddy_copilot).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::Copilot).to receive(:db_copilot_licenses).and_return(10)
      addon = {id: "freddy_copilot_freshservice_usd_monthly", quantity: 2}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::Copilot.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, copilot_entity_response.merge({result: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10}], resync: true})
    end

    it 'resync not needed for having only account admin with copilot license' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:freddy_copilot).and_return(true)
      allow_any_instance_of(Account).to receive(:copilot_enabled_users).and_return([1])
      allow_any_instance_of(Account).to receive(:agents).and_return([Account.current.admin_task_agents.first.agent])
      addon = {id: "freddy_copilot_freshservice_usd_monthly", quantity: 2}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      copilot_obj = Billing::Handler::Entities::Copilot.new(params: params, existing_addons: [addon].deep_dup)
      copilot_obj.instance_variable_set(:@db_copilot_licenses, nil)
      response = copilot_obj.perform
      assert_equal response, copilot_entity_response.merge({result: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 2}], resync: false})
    end

    it 'resync needed for having more copilot users than db' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:freddy_copilot).and_return(true)
      allow_any_instance_of(Account).to receive(:copilot_enabled_users).and_return([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
      allow_any_instance_of(Account).to receive(:agents).and_return([Account.current.admin_task_agents.first.agent])
      addon = {id: "freddy_copilot_freshservice_usd_monthly", quantity: 2}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      copilot_obj = Billing::Handler::Entities::Copilot.new(params: params, existing_addons: [addon].deep_dup)
      copilot_obj.instance_variable_set(:@db_copilot_licenses, nil)
      response = copilot_obj.perform
      assert_equal response, copilot_entity_response.merge({result: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10}], resync: true})
    end
  end

  context 'downgrade?' do
    it 'should return false if featue freddy_copilot is not present' do
      allow_any_instance_of(Subscription).to receive(:copilot_plan?).and_return(false)
      expect(described_class.downgrade?({}, @account.subscription)).to eq(false)
    end

    it 'should return true if new subscription licenses count is lesser than existing subscription' do
      allow_any_instance_of(Subscription).to receive(:copilot_plan?).and_return(true)
      allow_any_instance_of(Account).to receive(:subscribed_freddy_addon_licenses).and_return(15)
      expect(described_class.downgrade?({copilot: 10}, @account.subscription)).to eq(true)
    end

    it 'should return false if new subscription licenses count is greater than existing subscription' do
      allow_any_instance_of(Subscription).to receive(:copilot_plan?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:subscribed_freddy_addon_licenses).and_return(15)
      expect(described_class.downgrade?({copilot: 16}, @account.subscription)).to eq(false)
    end
  end
end
