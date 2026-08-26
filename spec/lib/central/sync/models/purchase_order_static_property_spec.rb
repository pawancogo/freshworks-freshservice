# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::PurchaseOrderStaticProperty do
  describe '#sync' do
    it 'should push data to central and sync status should be completed' do
      job_id = '123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'purchase_order_static_property'}).persist
      params = {job_id: job_id, model: 'purchase_order_static_property', meta: 'testing_meta', pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'purchase_order_static_property'}).persist
      params = {job_id: job_id, model: 'purchase_order_static_property', meta: 'testing_meta', pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
