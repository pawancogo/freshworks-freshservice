# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::ChangeField do
  include Itil::AdminHelper
  include ResyncHelper

  describe '#sync' do
    before do
      @change_field = create_custom_field('change')
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'change_field_sync' }
      let(:entity) { @change_field }
    end
    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321b'
      params = {job_id: job_id, model: 'change_field', meta: 'testing_meta', id: [@change_field.id], pipeline: 'central'}
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321c'
      update_time(@change_field)
      params = {job_id: job_id, model: 'change_field', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      update_time(@change_field)
      params = {job_id: job_id, model: 'change_field', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      test_status_completed(job_id, params)
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'change_field'}).persist
      params = {job_id: job_id, model: 'change_field', meta: 'testing_meta', id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    it 'should test if default fields does not get synced' do
      job_id = '123a-321e'
      group_field = Account.current.change_fields.find_by(field_type: 'default_group')
      params = {job_id: job_id, model: 'change_field', meta: 'testing_meta', id: [group_field.id], pipeline: 'central'}
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'change_field' }).persist
      expect_any_instance_of(Itil::ChangeField).to receive(:collect_properties_v2).never
      expect_any_instance_of(Itil::ChangeField).to receive(:push_to_central_v2).never
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should test if default fields does not gets synced despite empty query conditions' do
      job_id = '123a-321e'
      group_field = Account.current.change_fields.find_by(field_type: 'default_agent')
      allow_any_instance_of(Central::Sync::Models::Base).to receive(:query_conditions).and_return(String.new)
      params = {job_id: job_id, model: 'change_field', meta: 'testing_meta', id: [group_field.id], pipeline: 'central'}
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'change_field' }).persist
      expect_any_instance_of(Itil::ChangeField).to receive(:collect_properties_v2).with('default_agent').never
      expect_any_instance_of(Itil::ChangeField).to receive(:push_to_central_v2).with('default_agent').never
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    def test_status_completed(job_id, params)
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'change_field' }).persist
      expect_any_instance_of(Itil::ChangeField).to receive(:collect_properties_v2).with({ payload_type: 'change_field_sync', meta: 'testing_meta', re_sync: true }).at_least(:once)
      expect_any_instance_of(Itil::ChangeField).to receive(:push_to_central_v2).at_least(:once)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end
  end
end
