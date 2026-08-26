# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::PurchaseOrderForm do
  describe '#sync' do
    before_all do
      create_purchase_order_form(@account)
      @account.purchase_order_form.update({fields: [{label: 'mm_dropdown', visible: true, id: nil, choices: [{value: 'Second Choice', id: '2', position: 1}, {value: 'First Choice', id: '1', position: 2}], action: 'create', type: 1003, position: 9, name: 'mm_dropdown'}]})
    end

    def create_purchase_order_form(account)
      po_form = account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      po_form.save!
    end

    it 'should push data to central and sync status should be completed using account_id' do
      job_id = '123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'purchase_order_form'}).persist
      params = {job_id: job_id, model: 'purchase_order_form', meta: 'testing_meta', pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should account sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'purchase_order_form'}).persist
      params = {job_id: job_id, model: 'purchase_order_form', meta: 'testing_meta', pipeline: 'central'}
      allow_any_instance_of(Pom::PurchaseOrderFormFieldChoice).to receive(:collect_properties_v2).and_raise(StandardError)
      allow_any_instance_of(Pom::PurchaseOrderFormField).to receive(:collect_properties_v2).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
