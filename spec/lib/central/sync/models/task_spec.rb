# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Task do
  include TicketHelper
  include Itil::ItilModuleHelper

  describe '#sync' do

    before_all do
      @ticket = create_ticket
      @task = create_task({ taskable_id: @ticket.id, taskable_type: Helpdesk::Ticket.name })
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'task_sync' }
      let(:entity) { @task }
    end
    it 'should push data to central and sync status should be completed' do
      job_id = '123a-321b'
      ticket = create_ticket
      create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'task'}).persist
      expect_any_instance_of(Itil::ItTask).to receive(:collect_properties_v2).with({payload_type: 'task_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Itil::ItTask).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'task', meta: 'testing_meta', ticket_id: ticket.id, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321c'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'task'}).persist
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      params = {job_id: job_id, model: 'task', meta: 'testing_meta', ticket_id: 232, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321f'
      ticket = create_ticket
      task = create_task({ taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name })
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'task' }).persist
      expect_any_instance_of(Itil::ItTask).to receive(:collect_properties_v2).with({ payload_type: 'task_sync', meta: 'testing_meta', re_sync: true }).once
      expect_any_instance_of(Itil::ItTask).to receive(:push_to_central_v2).once
      params = { job_id: job_id, model: 'task', meta: 'testing_meta', id: [task.id], pipeline: 'central' }
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end
  end

  describe '#parse_taskable_id_and_type' do
    let(:params) { {job_id: '123-456', model: 'task', meta: 'testing_meta', pipeline: 'central'} }

    it 'should assign proper taskable type and id using ticket_id' do
      sync_instance = described_class.new(params.merge(ticket_id: 12))
      expect(sync_instance.taskable_id).to eq(12)
      expect(sync_instance.taskable_type).to eq(Helpdesk::Ticket.name)
    end

    it 'should assign proper taskable type and id using problem_id' do
      sync_instance = described_class.new(params.merge(problem_id: 32))
      expect(sync_instance.taskable_id).to eq(32)
      expect(sync_instance.taskable_type).to eq(Itil::Problem.name)
    end

    it 'should assign proper taskable type and id using change_id' do
      sync_instance = described_class.new(params.merge(change_id: 43))
      expect(sync_instance.taskable_id).to eq(43)
      expect(sync_instance.taskable_type).to eq(Itil::Change.name)
    end

    it 'should assign proper taskable type and id using release_id' do
      sync_instance = described_class.new(params.merge(release_id: 45))
      expect(sync_instance.taskable_id).to eq(45)
      expect(sync_instance.taskable_type).to eq(Itil::Release.name)
    end
  end
end
