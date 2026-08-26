# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::PurchaseOrder do
  include Pom::PurchaseOrderHelper
  include ResyncHelper

  describe '#sync' do

    before do
      @po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      @po_form.save!
      @purchase_order = create_purchase_order
    end

    after do
      @po_form.destroy!
    end

    it_should_behave_like :Resync_models do
      let(:payload_type) { 'purchase_order_sync' }
      let(:entity) { @purchase_order }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '984vin-3434'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'purchase_order'}).persist
      expect_any_instance_of(Pom::PurchaseOrder).to receive(:collect_properties_v2).with({payload_type: 'purchase_order_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Pom::PurchaseOrder).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'purchase_order', meta: 'testing_meta', id: [@purchase_order.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '983d-347s'
      update_time(@purchase_order)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'purchase_order'}).persist
      expect_any_instance_of(Pom::PurchaseOrder).to receive(:collect_properties_v2).with({payload_type: 'purchase_order_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Pom::PurchaseOrder).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'purchase_order', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '9843d-347r'
      update_time(@purchase_order)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'purchase_order'}).persist
      expect_any_instance_of(Pom::PurchaseOrder).to receive(:collect_properties_v2).with({payload_type: 'purchase_order_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Pom::PurchaseOrder).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'purchase_order', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '9849n-347g'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'purchase_order'}).persist
      params = {job_id: job_id, model: 'purchase_order', meta: 'testing_meta', id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
