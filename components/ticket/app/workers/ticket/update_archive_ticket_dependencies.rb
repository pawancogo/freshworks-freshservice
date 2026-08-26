# frozen_string_literal: true
module Ticket
  class UpdateArchiveTicketDependencies < BaseWorker
    sidekiq_options queue: :update_archive_ticket_dependencies

    def perform(args)
      begin
        @archived_entry = Account.current.archived_tickets.find_by(display_id: args[:ticket_id])
        @ticket = Account.current.tickets.find_by(display_id: args[:ticket_id])
        Thread.current[:is_from_migration] = true
        @archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(args[:ticket_id], @archived_entry)
        if @archived_ticket
          archived_ticket_create
          ticket_archived
        else
          Rails.logger.error "Error while loading archived ticket associations - ticket_id: #{args[:ticket_id]} and account_id : #{Account.current.id}"
        end
      rescue Exception => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.error "Exception occurred while handling the dependencies - account_id: #{Account.current.id}, ticket_id: #{args[:ticket_id]}, message: #{e.message}"
      end
    end

    private

    def archived_ticket_create
      @archived_ticket.generate_event_id
      # Handling archived_ticket_create
      @archived_ticket.update_archived_es_index
      @archived_ticket.push_archival_central_payload
      # Handling archived_ticket_create dependencies -> archived_note_create and archived_requested_item_create payload
      @archived_ticket.update_archived_dependencies
    end

    def ticket_archived
      @archived_entry.generate_event_id
      # Handling ticket_archived central payload
      @archived_entry.push_ticket_archived_central_payload
      # Handling ticket_archived dependencies -> note_archived and requested_item_archived payload
      # TODO: Uncomment the below line after TicketArchivalMigration. Tracked Here: FS-199331
      @archived_entry.push_archived_dependencies
      # Handling ticket_archived search payload
      @archived_entry.remove_es_document
    end
  end
end
