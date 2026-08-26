
# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Approval do
  include Itil::ItilModuleHelper
  describe '#sync' do
    before_all do
      @user = create_dummy_customer
      @change = create_change({requester_id: @user.id})
      @approval = create_approval(approvable: @change, member_id: @user.id)
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'approval_sync' }
      let(:entity) { @approval }
    end
    it 'should push data to central and sync status should be completed' do
      job_id = '123a-321b'
      params = {job_id: job_id, model: 'approval', meta: 'testing_meta', change_id: @change.id, pipeline: 'all'}
      test_with_completed_status(job_id, params)
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321d'
      params = {job_id: job_id, model: 'approval', meta: 'testing_meta', pipeline: 'all', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access}
      test_with_completed_status(job_id, params)
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      params = {job_id: job_id, model: 'approval', meta: 'testing_meta', pipeline: 'all', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access}
      test_with_completed_status(job_id, params)
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321c'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'approval'}).persist
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      params = {job_id: job_id, model: 'approval', meta: 'testing_meta', ticket_id: 232}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321f'
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'approval' }).persist
      expect_any_instance_of(Itil::Approval).to receive(:collect_properties_v2).with({ payload_type: 'approval_sync', meta: 'testing_meta', re_sync: true }).once
      expect_any_instance_of(Itil::Approval).to receive(:push_to_central_v2).once
      params = { job_id: job_id, model: 'approval', meta: 'testing_meta', id: [@approval.id], pipeline: 'central' }
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    def test_with_completed_status(job_id, params)
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'approval' }).persist
      expect_any_instance_of(Itil::Approval).to receive(:collect_properties_v2).with({ payload_type: 'approval_sync', meta: 'testing_meta', re_sync: true }).at_least(:once)
      expect_any_instance_of(Itil::Approval).to receive(:push_to_central_v2).at_least(:once)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end
  end

  describe '#parse_approvable_id_and_type' do
    let(:params) { {job_id: '123-456', model: 'approval', meta: 'testing_meta'} }

    it 'should assign proper approvable type and id using ticket_id' do
      sync_instance = described_class.new(params.merge(ticket_id: 12))
      expect(sync_instance.approvable_id).to eq(12)
      expect(sync_instance.approvable_type).to eq(Helpdesk::Ticket.name)
    end

    it 'should assign proper approvable type and id using change_id' do
      sync_instance = described_class.new(params.merge(change_id: 32))
      expect(sync_instance.approvable_id).to eq(32)
      expect(sync_instance.approvable_type).to eq(Itil::Change.name)
    end
  end
end
