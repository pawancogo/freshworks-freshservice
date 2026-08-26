# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Entities::AgentQuantity do

  context 'without params' do # this case wont come from CB. But for External use
    it 'it should give empty response if the value is not there' do
      response = Billing::Handler::Entities::AgentQuantity.new(params: {}).perform
      assert_equal response, agent_entity_response
    end
  end

  context 'With correct license in CB' do

    it 'Should return correct agent limit if db count < cb count' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..10))
      params = ubx_subscription_object
      response = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 100)).perform
      assert_equal response, agent_entity_response.merge({result: {agent_limit: 100}})
    end

    it 'Should return correct agent limit if db count == cb count' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..100))
      params = ubx_subscription_object
      response = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 100)).perform
      assert_equal response, agent_entity_response.merge({result: {agent_limit: 100}})
    end

  end

  context 'with incorrect license in CB' do
    it 'Should return correct agent limit if db count > cb count' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..100))
      params = ubx_subscription_object
      response = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 10)).perform
      assert_equal response, agent_entity_response.merge({result: {agent_limit: 100}, resync: true})
    end
  end

  context 'sprout plan check' do
    it 'Should return 3 with resync false if cb_agent_limit == db_agent_limit == 3' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..3))
      params = ubx_subscription_object
      response = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 3, plan_id: 'sprout_annual')).perform
      assert_equal response, agent_entity_response.merge({result: {agent_limit: 3}, resync: false})
    end

    it 'Should return 3 with resync false if cb_agent_limit > db_agent_limit and cb_agent_limit && db_agent_limit <= 3 ' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..2))
      params = ubx_subscription_object
      response = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 3, plan_id: 'sprout_annual')).perform
      assert_equal response, agent_entity_response.merge({result: {agent_limit: 3}, resync: false})
    end

    it 'Should return db_agents if cb_agent_limit > 3 and db_agents < 3' do
     allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..2))
     params = ubx_subscription_object
     response = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 10, plan_id: 'sprout_annual')).perform
     assert_equal response, agent_entity_response.merge({result: {agent_limit: 2}, resync: true})
   end

    it 'Should return resync true if cb_count < db_count and cb_count & db_count < 3' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..2))
      params = ubx_subscription_object
      response = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 1, plan_id: 'sprout_annual')).perform
      assert_equal response, agent_entity_response.merge({result: {agent_limit: 2}, resync: false})
    end

    it 'Should return correct agent limit if db count > 3 and  cb count > 3' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..100))
      params = ubx_subscription_object
      response = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 10, plan_id: 'sprout_annual')).perform
      assert_equal response, agent_entity_response.merge({result: {agent_limit: 3}, resync: true})
    end

    it 'should update the agent quantity' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..100))
      params = ubx_subscription_object
      options = {cloud_change_helper: {esm_to_itsm: true, agent_limit: 12}}
      agent_quantity_handler = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 10, plan_id: 'sprout_annual'), existing_addons: [], options: options)
      response = agent_quantity_handler.perform
      assert_equal response, agent_entity_response.merge({result: {agent_limit: 12}, resync: true})
    end

    it 'should update the agent quantity if esm_to_itsm false' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..100))
      params = ubx_subscription_object
      options = {cloud_change_helper: {esm_to_itsm: false, agent_limit: 12}}
      agent_quantity_handler = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 10, plan_id: 'sprout_annual'), existing_addons: [], options: options)
      response = agent_quantity_handler.perform
      assert_equal response, agent_entity_response.merge({result: {agent_limit: 3}, resync: true})
    end

    it 'should not update agent limt if esm_to_itsm true and quantity less than existing plan quantity' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..100))
      params = ubx_subscription_object
      options = {cloud_change_helper: {esm_to_itsm: true, agent_limit: 2}}
      agent_quantity_handler = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 10, plan_id: 'sprout_annual'), existing_addons: [], options: options)
      response = agent_quantity_handler.perform
      assert_equal response, agent_entity_response.merge({result: {agent_limit: 10}, resync: false})
    end

    it 'should raise error while updating agent quantity more than 3 agents on sprout plan' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..100))
      params = ubx_subscription_object
      options = {cloud_change_helper: {esm_to_itsm: false, agent_limit: 12}}
      agent_quantity_handler = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 10, plan_id: 'sprout_annual'), existing_addons: [], options: options)
      response = agent_quantity_handler.populate_errors
      assert_equal response, ('A maximum of 3 agents can be provisioned in your current Freshservice subscription. Please choose a different plan if you need more agent licenses.')
    end

    it 'should populate maximum agent quantity  when plan quantity lesser than change agent quantity' do
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..100))
      params = ubx_subscription_object
      options = {cloud_change_helper: {esm_to_itsm: false, agent_limit: 12}}
      agent_quantity_handler = Billing::Handler::Entities::AgentQuantity.new(params: params[:subscription].merge(plan_quantity: 2, plan_id: 'sprout_annual'), existing_addons: [], options: options)
      response = agent_quantity_handler.populate_errors
      assert_equal response, ('100 Agents')
    end
  end

  context 'downgrade?' do
    it 'should return true if new agent limit is lesser than existing quantity' do
      allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(105)
      expect(described_class.downgrade?({agent_limit: 100}, @account.subscription)).to eq(true)
    end

    it 'should return false if new agent limit is greater than existing quantity' do
      allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(100)
      expect(described_class.downgrade?({agent_limit: 105}, @account.subscription)).to eq(false)
    end

    it 'should return plan agent limit' do
      allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(100)
      expect(described_class.agent_limit({plan_quantity: 105})).to eq(105)
    end
  end
end
