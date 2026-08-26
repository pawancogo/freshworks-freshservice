# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::ContractTypeField do
  include Cmdb::CmdbTestHelper
  include ResyncHelper

  describe '#sync' do

    before do
      @contract_type = create_contract_type
      @type_field = create_custom_field_for_contract_type(@contract_type.id)
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'contract_type_field_sync' }
      let(:entity) { @type_field }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '984vin-3434'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'contract_type_field'}).persist
      expect_any_instance_of(Cmdb::ContractTypeField).to receive(:collect_properties_v2).with({payload_type: 'contract_type_field_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Cmdb::ContractTypeField).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'contract_type_field', meta: 'testing_meta', id: [@type_field.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using contract_type_field_id' do
      job_id = '984vin-3478'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'contract_type_field'}).persist
      expect_any_instance_of(Cmdb::ContractTypeField).to receive(:collect_properties_v2).with({payload_type: 'contract_type_field_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Cmdb::ContractTypeField).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'contract_type_field', meta: 'testing_meta', contract_type_id: [@type_field.contract_type_id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '983d-347s'
      update_time(@type_field)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'contract_type_field'}).persist
      expect_any_instance_of(Cmdb::ContractTypeField).to receive(:collect_properties_v2).with({payload_type: 'contract_type_field_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::ContractTypeField).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'contract_type_field', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '9843d-347r'
      update_time(@type_field)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'contract_type_field'}).persist
      expect_any_instance_of(Cmdb::ContractTypeField).to receive(:collect_properties_v2).with({payload_type: 'contract_type_field_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::ContractTypeField).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'contract_type_field', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '9849n-347g'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'time_sheet'}).persist
      params = {job_id: job_id, model: 'contract_type_field', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
