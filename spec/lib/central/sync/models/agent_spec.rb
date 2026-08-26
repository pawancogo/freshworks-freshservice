# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Agent do
  include UsersHelper
  include ResyncHelper

  describe '#sync' do
    before do
      @account.reload
      user = create_agent_object(@account)
      user.save
      @agent = user.agent
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'agent_sync' }
      let(:entity) { @agent }
    end
    it 'should push data to central and sync status should be completed using user_id' do
      job_id = '123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'agent'}).persist
      expect_any_instance_of(Agent).to receive(:collect_properties_v2).with({payload_type: 'agent_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Agent).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'agent', meta: 'testing_meta', user_id: @agent.user_id, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321c'
      update_time(@agent)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'agent'}).persist
      expect_any_instance_of(Agent).to receive(:collect_properties_v2).with({payload_type: 'agent_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Agent).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'agent', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      update_time(@agent)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'agent'}).persist
      expect_any_instance_of(Agent).to receive(:collect_properties_v2).with({payload_type: 'agent_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Agent).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'agent', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321f'
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'agent' }).persist
      expect_any_instance_of(Agent).to receive(:collect_properties_v2).with({ payload_type: 'agent_sync', meta: 'testing_meta', re_sync: true }).once
      expect_any_instance_of(Agent).to receive(:push_to_central_v2).once
      params = { job_id: job_id, model: 'agent', meta: 'testing_meta', id: [@agent.id], pipeline: 'central' }
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should agent sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'agent'}).persist
      params = {job_id: job_id, model: 'agent', meta: 'testing_meta', user_id: 123, pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    context 'when USER_CENTRAL_PAYLOAD_NEW redis key is set' do
      it 'should not override collect_properties_v2 and push_to_central_v2 with out params in model' do
        BaseRedis.set_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW, true)
        result = @agent.collect_properties_v2({ payload_type: 'agent_sync', meta: {}, re_sync: true })
        expect(result).to be_an_instance_of(Hash)
        expect(result[:payload_type]).to be_eql('agent_sync')
        push_result = @agent.send(:push_to_central_v2, result)
        expect(push_result).to be_truthy
      ensure
        BaseRedis.remove_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
      end
    end
  end
end
