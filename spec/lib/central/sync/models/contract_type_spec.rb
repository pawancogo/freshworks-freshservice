# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::ContractType do
  include Cmdb::CmdbTestHelper
  include ResyncHelper

  describe '#sync' do

    before do
      @contract_type = create_contract_type
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'contract_type_sync' }
      let(:entity) { @contract_type }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '984vin-3434'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'contract_type'}).persist
      expect_any_instance_of(Cmdb::ContractType).to receive(:collect_properties_v2).with({payload_type: 'contract_type_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Cmdb::ContractType).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'contract_type', meta: 'testing_meta', id: [@contract_type.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using contract_type_id' do
      job_id = '984vin-3478'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'contract_type'}).persist
      expect_any_instance_of(Cmdb::ContractType).to receive(:collect_properties_v2).with({payload_type: 'contract_type_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Cmdb::ContractType).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'contract_type', meta: 'testing_meta', contract_type_id: [@contract_type.contract_type_id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '983d-347s'
      update_time(@contract_type)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'contract_type'}).persist
      expect_any_instance_of(Cmdb::ContractType).to receive(:collect_properties_v2).with({payload_type: 'contract_type_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::ContractType).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'contract_type', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '9843d-347r'
      update_time(@contract_type)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'contract_type'}).persist
      expect_any_instance_of(Cmdb::ContractType).to receive(:collect_properties_v2).with({payload_type: 'contract_type_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::ContractType).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'contract_type', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '9849n-347g'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'time_sheet'}).persist
      params = {job_id: job_id, model: 'contract_type', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
