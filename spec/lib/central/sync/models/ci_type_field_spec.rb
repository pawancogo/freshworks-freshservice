# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::CiTypeField do
  include Cmdb::CmdbTestHelper
  include ResyncHelper

  describe '#sync' do
    before do
      @cmdb_ci_type = create_ci_type
      @cmdb_ci_type_field = create_ci_type_field(ci_type_id: @cmdb_ci_type.id)
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'ci_type_field_sync' }
      let(:entity) { @cmdb_ci_type_field }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'ci_type_field'}).persist
      expect_any_instance_of(Cmdb::CiTypeField).to receive(:collect_properties_v2).with({payload_type: 'ci_type_field_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Cmdb::CiTypeField).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'ci_type_field', meta: 'testing_meta', id: [@cmdb_ci_type_field.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using ci_type_id' do
      job_id = '123a-321c'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'ci_type_field'}).persist
      expect_any_instance_of(Cmdb::CiTypeField).to receive(:collect_properties_v2).with({payload_type: 'ci_type_field_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Cmdb::CiTypeField).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'ci_type_field', meta: 'testing_meta', ci_type_id: @cmdb_ci_type.id, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321d'
      update_time(@cmdb_ci_type_field)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'ci_type_field'}).persist
      expect_any_instance_of(Cmdb::CiTypeField).to receive(:collect_properties_v2).with({payload_type: 'ci_type_field_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::CiTypeField).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'ci_type_field', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321e'
      update_time(@cmdb_ci_type_field)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'ci_type_field'}).persist
      expect_any_instance_of(Cmdb::CiTypeField).to receive(:collect_properties_v2).with({payload_type: 'ci_type_field_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::CiTypeField).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'ci_type_field', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321f'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'ci_type_field'}).persist
      params = {job_id: job_id, model: 'ci_type_field', meta: 'testing_meta', id: [Faker::Number.digit], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
