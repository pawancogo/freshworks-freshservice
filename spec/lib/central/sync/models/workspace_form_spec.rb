# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Central::Sync::Models::WorkspaceForm, account_mode: :msp do
  describe '#sync' do
    let(:job_id) { SecureRandom.uuid }
    let(:meta) { Faker::Lorem.word }
    let(:sync_params) { {job_id: job_id, account_id: Account.current.id, entity: 'workspace_form'} }
    let(:params) { {job_id: job_id, model: 'workspace_form', meta: meta, pipeline: 'central'} }

    context 'on successful sync' do
      it 'should push data to central and sync status should be completed using account_id' do
        Central::SyncStatus.new(sync_params).persist
        described_class.new(params).sync
        sync_status = Central::SyncStatus.fetch(job_id)
        expect(sync_status&.status).to eq('COMPLETED')
      end
    end

    context 'on sync failure' do
      it 'should sync status with error' do
        Central::SyncStatus.new(sync_params).persist
        allow_any_instance_of(WorkspaceFormFieldChoice).to receive(:collect_properties_v2).and_raise(StandardError)
        allow_any_instance_of(WorkspaceFormField).to receive(:collect_properties_v2).and_raise(StandardError)
        described_class.new(params).sync
        sync_status = Central::SyncStatus.fetch(job_id)
        expect(sync_status&.status).to eq('ERROR')
      end
    end

    context 'when status is not found' do
      it 'should return nil' do
        described_class.new(params).sync
        sync_status = Central::SyncStatus.fetch(job_id)
        expect(sync_status).to be_nil
      end
    end
  end
end
