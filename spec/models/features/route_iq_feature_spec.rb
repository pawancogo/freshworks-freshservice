# frozen_string_literal: true
require 'spec_helper'

RSpec.describe RouteIqFeature, type: :model do

  context 'after_create callback' do
    before(:each) do
      @account.features.route_iq.destroy
      @account.clear_account_features_cache
      @account.reload
    end

    it 'should enqueue data sync to route iq service' do
      redis_key = Itil::RedisKeys::ROUTE_IQ_DATA_DROP

      allow(BaseRedis).to receive(:sorted_key_exists).with(redis_key, @account.id).and_return(false)
      allow(BaseRedis).to receive(:remove_others_sorted_key).with(redis_key, @account.id)
      expect(IntelligentAssignment::Public::AccountService).to receive(:execute).with(operation: 'create', migrate_data: true)
      @account.features.route_iq.create
    end
  end

  context 'should seed default assignment policies' do

    it 'should not seed via feature callback in signup flow' do
      RequestStore.store[:workspace_creation_seeding] = {template_type: 'it'}
      Account.current.assignment_policies.destroy_all
      Account.current.add_feature(:route_iq)
      expect(Account.current.assignment_policies.count).to eq(0)
      RequestStore.store[:workspace_creation_seeding] = nil
    end

    it 'should seed' do
      Account.current.assignment_policies.destroy_all
      Account.current.add_feature(:route_iq)
      expect(Account.current.assignment_policies.count).to eq(3)
    end

    it 'should not seed if redis key exist' do
      allow(BaseRedis).to receive(:sorted_key_exists).and_return(true)
      Account.current.assignment_policies.destroy_all
      Account.current.add_feature(:route_iq)
      expect(Account.current.assignment_policies.count).to eq(0)
    end

    after(:each) do
      Account.current.remove_feature(:route_iq)
    end
  end

  context '#sync_to_route_iq_service' do
    let(:feature) { RouteIqFeature.new }
    let(:redis_key) { Itil::RedisKeys::ROUTE_IQ_DATA_DROP }

    before do
      allow(BaseRedis).to receive(:remove_others_sorted_key)
      allow(IntelligentAssignment::Public::AccountService).to receive(:execute)
    end

    it 'should call AccountService.execute with migrate_data: true when data does not exist' do
      allow(BaseRedis).to receive(:sorted_key_exists).and_return(false)
      expect(IntelligentAssignment::Public::AccountService).to receive(:execute).with(operation: 'create', migrate_data: true)
      feature.send(:sync_to_route_iq_service)
    end

    it 'should call AccountService.execute with migrate_data: false when data exists' do
      allow(BaseRedis).to receive(:sorted_key_exists).and_return(true)
      expect(IntelligentAssignment::Public::AccountService).to receive(:execute).with(operation: 'create', migrate_data: false)
      feature.send(:sync_to_route_iq_service)
    end
  end

  context '#trigger_post_signup_callbacks' do
    let(:feature) { RouteIqFeature.new }

    it 'should call sync_to_route_iq_service' do
      expect(feature).to receive(:sync_to_route_iq_service)
      feature.trigger_post_signup_callbacks
    end
  end
end
