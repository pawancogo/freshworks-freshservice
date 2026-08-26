# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Vendor do
  include Cmdb::VendorHelper
  include ResyncHelper

  describe '#sync' do

    before do
      @vendor = create_itil_vendor
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'vendor_sync' }
      let(:entity) { @vendor }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '984vin-3478'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'vendor'}).persist
      expect_any_instance_of(Itil::Vendor).to receive(:collect_properties_v2).with({payload_type: 'vendor_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Itil::Vendor).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'vendor', meta: 'testing_meta', id: [@vendor.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '983d-347s'
      update_time(@vendor)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'vendor'}).persist
      expect_any_instance_of(Itil::Vendor).to receive(:collect_properties_v2).with({payload_type: 'vendor_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Itil::Vendor).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'vendor', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '9843d-347r'
      update_time(@vendor)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'vendor'}).persist
      expect_any_instance_of(Itil::Vendor).to receive(:collect_properties_v2).with({payload_type: 'vendor_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Itil::Vendor).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'vendor', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '9849n-347g'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'time_sheet'}).persist
      params = {job_id: job_id, model: 'vendor', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
  context 'when send_to_esv2_and_central is called on Product' do
    it 'sends common Uuid to both search and central' do
      vendor = create_itil_vendor
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        vendor.send_to_esv2_and_central
        search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid'].split('-').first
        central_uuid = FreshPipe.jobs.first['args'][0]['params']['event_uuid']
        expect(central_uuid).to eq(search_uuid)
      end
    end
  end
end
