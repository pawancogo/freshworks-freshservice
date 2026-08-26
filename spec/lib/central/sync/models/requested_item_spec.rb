# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::RequestedItem do
  include Itil::AdminHelper
  include Catalog::ItemHelper
  include ResyncHelper

  describe '#sync' do
    let(:service_request) { create_service_request }
    before_all do
      category = create_service_category
      item = create_service_item(category.id)
      @service_request = create_service_request
      @req_item = create_catalog_requested_item(@service_request.id, item.id, 1)
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'requested_item_sync' }
      let(:entity) { @req_item }
    end
    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321b'
      params = { job_id: job_id, model: 'requested_item', meta: 'testing_meta', id: [@req_item.id], pipeline: 'central' }
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using servive_rquest_id' do
      job_id = '123a-321b'
      params = { job_id: job_id, model: 'requested_item', meta: 'testing_meta', service_request_id: [@req_item.service_request_id], pipeline: 'central' }
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321c'
      update_time(@req_item)
      params = { job_id: job_id, model: 'requested_item', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central' }
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      update_time(@req_item)
      @req_item.update_column(:updated_at, Time.zone.now + 11.days) # ensure record is in range (matches catalog_item_spec pattern)
      params = { job_id: job_id, model: 'requested_item', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central' }
      test_status_completed(job_id, params)
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'requested_item' }).persist
      params = { job_id: job_id, model: 'requested_item', meta: 'testing_meta', id: [123], pipeline: 'central' }
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    def test_status_completed(job_id, params)
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'requested_item' }).persist
      expect_any_instance_of(Catalog::RequestedItem).to receive(:collect_properties_v2).with({payload_type: 'requested_item_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Catalog::RequestedItem).to receive(:push_to_central_v2).at_least(:once)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end
  end
end
