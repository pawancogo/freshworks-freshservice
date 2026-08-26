# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::ItilNestedField do
  include Itil::AdminHelper
  include ResyncHelper

  describe '#sync' do
    before do
      @custom_field = create_custom_field('release', { field_type: 'nested_field' })
      @nested_field = Account.current.itil_nested_fields.where(custom_form_field_id: @custom_field.id)
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'itil_nested_field_sync' }
      let(:entity) { @nested_field.first }
    end
    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321b'
      params = { job_id: job_id, model: 'itil_nested_field', meta: 'testing_meta', id: [@nested_field.first.id], pipeline: 'central' }
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321c'
      update_time(@nested_field.first)
      params = { job_id: job_id, model: 'itil_nested_field', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central' }
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      update_time(@nested_field.first)
      params = { job_id: job_id, model: 'itil_nested_field', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central' }
      test_status_completed(job_id, params)
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'itil_nested_field' }).persist
      params = { job_id: job_id, model: 'itil_nested_field', meta: 'testing_meta', id: [123], pipeline: 'central' }
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    def test_status_completed(job_id, params)
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'itil_nested_field' }).persist
      expect_any_instance_of(Itil::NestedField).to receive(:collect_properties_v2).with({ payload_type: 'itil_nested_field_sync', meta: 'testing_meta', re_sync: true }).at_least(:once)
      expect_any_instance_of(Itil::NestedField).to receive(:push_to_central_v2).at_least(:once)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end
  end
end
