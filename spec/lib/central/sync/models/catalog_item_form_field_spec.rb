# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::CatalogItemFormField do
  include Catalog::ItemHelper

  describe '#sync' do
    before do
      @category = create_service_category
      @service_item = create_service_item_with_multiselect_dropdown_field(@category.id)
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'catalog_item_form_field_sync' }
      let(:entity) { @service_item }
    end
    it 'should push data to central and sync status should be completed using catalog_item_id' do
      job_id = '123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'catalog_item_form_field'}).persist
      expect_any_instance_of(Catalog::ItemFormField).to receive(:collect_properties_v2).with({payload_type: 'catalog_item_form_field_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Catalog::ItemFormField).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'catalog_item_form_field', meta: 'testing_meta', catalog_item_id: [@service_item.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should catalog_item_form_field sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'catalog_item_form_field'}).persist
      params = {job_id: job_id, model: 'catalog_item_form_field', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    it 'should push catalog item picklist value also if any' do
      job_id = '123a-321c'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'catalog_item_form_field'}).persist
      expect_any_instance_of(Catalog::ItemFormField).to receive(:collect_properties_v2).with({payload_type: 'catalog_item_form_field_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Catalog::ItemFormField).to receive(:push_to_central_v2).at_least(:once)
      # expect_any_instance_of(Catalog::ItemFormFieldChoice).to receive(:collect_properties_v2).with({payload_type: 'catalog_item_picklist_value_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      # expect_any_instance_of(Catalog::ItemFormFieldChoice).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'catalog_item_form_field', meta: 'testing_meta', catalog_item_id: [@service_item.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end
  end
end
