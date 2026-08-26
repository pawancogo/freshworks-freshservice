# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::CiType do
  include Cmdb::CmdbTestHelper
  include ResyncHelper

  describe '#sync' do

    before do
      @cmdb_ci_type = create_ci_type
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'ci_type_sync' }
      let(:entity) { @cmdb_ci_type }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = 'cmdb-ci-type-123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'ci_type'}).persist
      expect_any_instance_of(Cmdb::CiType).to receive(:collect_properties_v2).with({payload_type: 'ci_type_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Cmdb::CiType).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'ci_type', meta: 'testing_meta', id: [@cmdb_ci_type.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = 'cmdb-ci-type-123a-321c'
      update_time(@cmdb_ci_type)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'ci_type'}).persist
      expect_any_instance_of(Cmdb::CiType).to receive(:collect_properties_v2).with({payload_type: 'ci_type_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::CiType).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'ci_type', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = 'cmdb-ci-type-123a-321d'
      update_time(@cmdb_ci_type)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'ci_type'}).persist
      expect_any_instance_of(Cmdb::CiType).to receive(:collect_properties_v2).with({payload_type: 'ci_type_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::CiType).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'ci_type', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = 'cmdb-ci-type-123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'ci_type'}).persist
      dummy_id = Faker::Number.digit
      params = {job_id: job_id, model: 'ci_type', meta: 'testing_meta', id: [dummy_id], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
