
# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Status do
  include Itil::ItilModuleHelper
  include Itil::StatusHelper
  include ResyncHelper

  describe '#sync' do

    before do
      @release = create_custom_status(type: 'Itil::ReleaseField')
      @problem = create_custom_status(type: 'Itil::ProblemField')
      @change = create_custom_status(type: 'Itil::ChangeField')
    end

    it_should_behave_like :Resync_models do
      let(:payload_type) { 'status_sync' }
      let(:entity) { @release }
    end

    it_should_behave_like :Resync_models do
      let(:payload_type) { 'status_sync' }
      let(:entity) { @problem }
    end

    it_should_behave_like :Resync_models do
      let(:payload_type) { 'status_sync' }
      let(:entity) { @change }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321b'
      custom_field = @account.itil_statuses.where(custom_field_id: @change.custom_field_id)
      params = {job_id: job_id, model: 'status', meta: 'testing_meta', id: custom_field.ids, pipeline: 'all'}
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using module_type for change' do
      job_id = '123a-321b'
      params = {job_id: job_id, model: 'status', meta: 'testing_meta', module_type: 'change', pipeline: 'all'}
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using module_type for release' do
      job_id = '123a-321b'
      params = {job_id: job_id, model: 'status', meta: 'testing_meta', module_type: 'release', pipeline: 'all'}
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using module_type for problem' do
      job_id = '123a-321b'
      params = {job_id: job_id, model: 'status', meta: 'testing_meta', module_type: 'problem', pipeline: 'all'}
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321c'
      update_time(@change)
      params = {job_id: job_id, model: 'status', meta: 'testing_meta', pipeline: 'all', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access}
      test_status_completed(job_id, params)
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      update_time(@change)
      params = {job_id: job_id, model: 'status', meta: 'testing_meta', pipeline: 'all', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access}
      test_status_completed(job_id, params)
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'status'}).persist
      params = {job_id: job_id, model: 'status', meta: 'testing_meta', pipeline: 'all', release_id: 123}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    def test_status_completed(job_id, params)
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'status' }).persist
      expect_any_instance_of(Itil::Status).to receive(:collect_properties_v2).with({payload_type: 'status_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Itil::Status).to receive(:push_to_central_v2).at_least(:once)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end
  end

  describe '#parse_custom_field_id_and_type' do
    let(:params) { {job_id: '123-456', model: 'status', meta: 'testing_meta', pipeline: 'all'} }

    it 'should assign proper custom_field type and id using problem module_type' do
      sync_instance = described_class.new(params.merge(module_type: 'problem'))
      expect(sync_instance.custom_field_type).to eq(Itil::ProblemField.name)
    end

    it 'should assign proper custom_field type and id using change module_type' do
      sync_instance = described_class.new(params.merge(module_type: 'change'))
      expect(sync_instance.custom_field_type).to eq(Itil::ChangeField.name)
    end
    it 'should assign proper custom_field type and id using release module_type' do
      sync_instance = described_class.new(params.merge(module_type: 'release'))
      expect(sync_instance.custom_field_type).to eq(Itil::ReleaseField.name)
    end

  end
end
