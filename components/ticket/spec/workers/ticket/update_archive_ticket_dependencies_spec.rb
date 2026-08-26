# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Ticket::UpdateArchiveTicketDependencies, type: :worker do
  describe '#perform' do
    include TicketHelper
    include PushToCentralHelper
    include WorkspaceHelper
    include Catalog::ItemHelper
    include Ticket::ArchivalHelper

    it 'enqueues archived_ticket_create and ticket_archived when ticket is archived' do
      ticket = create_ticket({status: 5, requester_id: @agent.id})
      stub_archived_lego_record(ticket.id)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        args = {ticket_id: ticket.display_id}
        described_class.new.perform(args)
        archived_ticket_create_search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid']
        archived_ticket_create_central = central_v2_payload('archived_ticket_create')[:payload]
        ticket_archived_search_uuid = SearchV2::SearchPoller.jobs.last['args'][0]['uuid']
        ticket_archived_central = central_v2_payload('ticket_archived')[:payload]
        expect(archived_ticket_create_central[:uuid]).to eq(archived_ticket_create_search_uuid)
        expect(ticket_archived_central[:uuid]).to eq(ticket_archived_search_uuid)
        expect(SearchV2::SearchPoller.jobs.count).to eq(FreshPipe.jobs.count)
      end
    end

    it 'enqueues archived_note_create and note_archived when ticket has notes' do
      ticket = create_ticket({status: 5, requester_id: @agent.id})
      note = ticket.notes.new
      note.user_id = @agent.id
      note.save
      stub_archived_lego_record(ticket.id)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        args = {ticket_id: ticket.display_id}
        described_class.new.perform(args)
        archived_ticket_create_search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid']
        archived_ticket_create_central = central_v2_payload('archived_ticket_create')[:payload]
        ticket_archived_search_uuid = SearchV2::SearchPoller.jobs.last['args'][0]['uuid']
        ticket_archived_central = central_v2_payload('ticket_archived')[:payload]
        archived_note_create_search_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('archived_note_create') }[0]['args'][0]['uuid']
        archived_note_create_central = central_v2_payload('archived_note_create')[:payload]
        # TODO: Uncomment the below 3 lines after TicketArchivalMigration. Tracked Here: FS-199331
        # note_archived_search_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('note_archived') }[0]['args'][0]['uuid']
        # note_archived_central = central_v2_payload('note_archived')[:payload]
        # expect(note_archived_central[:uuid]).to eq(note_archived_search_uuid)
        expect(archived_note_create_central[:uuid]).to eq(archived_note_create_search_uuid)
        expect(archived_ticket_create_central[:uuid]).to eq(archived_ticket_create_search_uuid)
        expect(ticket_archived_central[:uuid]).to eq(ticket_archived_search_uuid)
        expect(SearchV2::SearchPoller.jobs.count).to eq(FreshPipe.jobs.count)
      end
    end

    it 'enqueues archived_requested_item_create and requested_item_archived when ticket has requested_item' do
      category = create_service_category
      service_item = create_service_item(category.id)
      service_request = create_service_request
      service_request.status = 5
      service_request.save
      requested_item_value(service_item, service_request)
      stub_archived_lego_record(service_request.id)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        args = {ticket_id: service_request.display_id}
        described_class.new.perform(args)
        archived_ticket_create_search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid']
        archived_ticket_create_central = central_v2_payload('archived_ticket_create')[:payload]
        ticket_archived_search_uuid = SearchV2::SearchPoller.jobs.last['args'][0]['uuid']
        ticket_archived_central = central_v2_payload('ticket_archived')[:payload]
        archived_requested_item_create_search_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('archived_requested_item_create') }[0]['args'][0]['uuid']
        archived_requested_item_create_central = central_v2_payload('archived_requested_item_create')[:payload]
        # TODO: Uncomment the below 3 lines after TicketArchivalMigration. Tracked Here: FS-199331
        # requested_item_archived_search_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('requested_item_archived') }[0]['args'][0]['uuid']
        # requested_item_archived_central = central_v2_payload('requested_item_archived')[:payload]
        # expect(requested_item_archived_central[:uuid]).to eq(requested_item_archived_search_uuid)
        expect(archived_requested_item_create_central[:uuid]).to eq(archived_requested_item_create_search_uuid)
        expect(archived_ticket_create_central[:uuid]).to eq(archived_ticket_create_search_uuid)
        expect(ticket_archived_central[:uuid]).to eq(ticket_archived_search_uuid)
        expect(SearchV2::SearchPoller.jobs.count).to eq(FreshPipe.jobs.count)
      end
    end

    it 'returns nil when a dummy method is called on the archived ticket' do
      ticket = create_ticket({status: 5, requester_id: @agent.id})
      stub_archived_lego_record(ticket.id)
      Ticket::UpdateArchiveTicketDependencies.new.perform({ticket_id: ticket.display_id})
      archived_ticket = Helpdesk::ArchivedDB::Ticket.find_by(display_id: ticket.display_id)
      expect(archived_ticket.dummy).to eq(nil)
    end
  end
end
