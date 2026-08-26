# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Tag do
  describe '#sync' do
    before_all do
      @tag = @account.tags.create(name: "TagB - #{Faker::Name.name}")
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'tag_sync' }
      let(:entity) { @tag }
    end
    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'tag'}).persist
      expect_any_instance_of(Helpdesk::Tag).to receive(:collect_properties_v2).with({payload_type: 'tag_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Helpdesk::Tag).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'tag', meta: 'testing_meta', id: [@tag.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'tag'}).persist
      params = {job_id: job_id, model: 'tag', meta: 'testing_meta', id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
