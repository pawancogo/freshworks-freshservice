# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::CatalogItem do
  include Catalog::ItemHelper
  include ResyncHelper

  describe '#sync' do
    before do
      @category = create_service_category
      @service_item = create_service_dummy_item_form(@category.id)
      @service_item.reload
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'catalog_item_sync' }
      let(:entity) { @service_item }
    end
    it 'should push data to central and sync status should be completed using display_id' do
      job_id = '123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'catalog_item'}).persist
      expect_any_instance_of(Catalog::Item).to receive(:collect_properties_v2).with({payload_type: 'catalog_item_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Catalog::Item).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'catalog_item', meta: 'testing_meta', display_id: [@service_item.display_id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321a'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'catalog_item'}).persist
      expect_any_instance_of(Catalog::Item).to receive(:collect_properties_v2).with({payload_type: 'catalog_item_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Catalog::Item).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'catalog_item', meta: 'testing_meta', id: [@service_item.id], status: 'published', pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321c'
      update_time(@service_item)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'catalog_item'}).persist
      expect_any_instance_of(Catalog::Item).to receive(:collect_properties_v2).with({payload_type: 'catalog_item_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Catalog::Item).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'catalog_item', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      update_time(@service_item)
      @service_item.update_column(:updated_at, Time.zone.now + 11.days)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'catalog_item'}).persist
      expect_any_instance_of(Catalog::Item).to receive(:collect_properties_v2).with({payload_type: 'catalog_item_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Catalog::Item).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'catalog_item', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should catalog_item sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'catalog_item'}).persist
      params = {job_id: job_id, model: 'catalog_item', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
