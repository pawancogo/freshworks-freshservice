# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::CmdbLocation do
  include Cmdb::CmdbTestHelper
  include ResyncHelper

  describe '#sync' do

    before do
      @cmdb_location = create_location
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'cmdb_location_sync' }
      let(:entity) { @cmdb_location }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = 'cmdb-location-123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'cmdb_location'}).persist
      expect_any_instance_of(Cmdb::Location).to receive(:collect_properties_v2).with({payload_type: 'cmdb_location_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Cmdb::Location).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'cmdb_location', meta: 'testing_meta', id: [@cmdb_location.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = 'cmdb-location-123a-321c'
      update_time(@cmdb_location)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'cmdb_location'}).persist
      expect_any_instance_of(Cmdb::Location).to receive(:collect_properties_v2).with({payload_type: 'cmdb_location_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::Location).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'cmdb_location', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = 'cmdb-location-123a-321d'
      update_time(@cmdb_location)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'cmdb_location'}).persist
      expect_any_instance_of(Cmdb::Location).to receive(:collect_properties_v2).with({payload_type: 'cmdb_location_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::Location).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'cmdb_location', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = 'cmdb-location-123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'cmdb_location'}).persist
      dummy_id = Faker::Number.digit
      params = {job_id: job_id, model: 'cmdb_location', meta: 'testing_meta', id: [dummy_id], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    it 'should include workspace_filter in central_properties payload when creating location' do
      properties = @cmdb_location.collect_properties_v2
      expect(properties[:central_properties][:workspace_filter]).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
  end
end
