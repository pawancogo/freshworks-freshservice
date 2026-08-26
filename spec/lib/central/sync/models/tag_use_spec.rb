# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::TagUse do
  include TicketHelper

  describe '#sync' do
    before_all do
      ticket = create_ticket
      ticket.save!
      @tag = ticket.tags.create(name: "TagA - #{Faker::Name.name}", account_id: @account.id)
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'tag_use_sync' }
      let(:entity) { @tag }
    end
    it 'should push data to central and sync status should be completed using ticket_id' do
      job_id = '123a-321b'
      ticket = create_ticket
      ticket.tags.create(name: "TagA - #{Faker::Name.name}", account_id: @account.id)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'tag_use'}).persist
      expect_any_instance_of(Helpdesk::TagUse).to receive(:collect_properties_v2).with({payload_type: 'tag_use_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Helpdesk::TagUse).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'tag_use', meta: 'testing_meta', ticket_id: ticket.id, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using user_id' do
      job_id = '123a-321b'
      user = add_new_user(@account)
      user.tags.create(name: "TagA - #{Faker::Name.name}", account_id: @account.id)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'tag_use'}).persist
      expect_any_instance_of(Helpdesk::TagUse).to receive(:collect_properties_v2).with({payload_type: 'tag_use_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Helpdesk::TagUse).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'tag_use', meta: 'testing_meta', user_id: user.id, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321c'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'tag_use'}).persist
      params = {job_id: job_id, model: 'tag_use', meta: 'testing_meta', ticket_id: 123, pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321f'
      ticket = create_ticket
      ticket.tags.create(name: "TagA - #{Faker::Name.name}", account_id: @account.id)
      tag_use = ticket.tag_uses.first
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'tag_use' }).persist
      expect_any_instance_of(Helpdesk::TagUse).to receive(:collect_properties_v2).with({ payload_type: 'tag_use_sync', meta: 'testing_meta', re_sync: true }).once
      expect_any_instance_of(Helpdesk::TagUse).to receive(:push_to_central_v2).once
      params = { job_id: job_id, model: 'tag_use', meta: 'testing_meta', id: [tag_use.id], pipeline: 'central' }
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end
  end

  describe '#parse_taggable_id_and_type' do
    let(:params) { {job_id: '123-456', model: 'tag_use', meta: 'testing_meta'} }

    it 'should assign proper taggable type and id using ticket_id' do
      sync_instance = described_class.new(params.merge(ticket_id: 12))
      expect(sync_instance.taggable_id).to eq(12)
      expect(sync_instance.taggable_type).to eq(Helpdesk::Ticket.name)
    end

    it 'should assign proper taggable type and id using user_id' do
      sync_instance = described_class.new(params.merge(user_id: 32))
      expect(sync_instance.taggable_id).to eq(32)
      expect(sync_instance.taggable_type).to eq(User.name)
    end
  end
end
