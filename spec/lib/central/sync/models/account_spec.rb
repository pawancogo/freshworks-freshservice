# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Account do
  describe '#sync' do

    it_should_behave_like :Resync_models do
      let(:payload_type) { 'account_sync' }
      let(:entity) { @account }
    end

    it 'should push data to central and sync status should be completed using account_id' do
      job_id = '123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'account'}).persist
      expect_any_instance_of(Account).to receive(:collect_properties_v2).with({payload_type: 'account_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Account).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'account', meta: 'testing_meta', pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should account sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'account'}).persist
      params = {job_id: job_id, model: 'account', meta: 'testing_meta', pipeline: 'central'}
      allow_any_instance_of(Account).to receive(:collect_properties_v2).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
