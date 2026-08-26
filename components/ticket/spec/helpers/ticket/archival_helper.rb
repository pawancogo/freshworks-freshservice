# frozen_string_literal: true
module Ticket
  module ArchivalHelper
    def stub_archived_lego_record(ticket_id = nil)
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
      return unless ticket_id
      archive_ticket_after_setting_as_closed(ticket_id)
    end

    def setup_archived_ticket_mocking(ticket)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
      allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
      archive_core = Archive::Core::Ticket.new
      association_data = archive_core.create_archive_entity_body(ticket)
      lego_record = archive_core.add_lego_record(ticket, association_data)
      allow(Lego::ArchivedRecord).to receive(:find).and_return(lego_record)
      stub_archived_lego_record(ticket.id)
    end

    def archive_ticket_after_setting_as_closed(ticket_id)
      ticket = Account.current.tickets.find(ticket_id)
      return unless ticket
      ticket.status = Ticket::TicketField::TicketStatus::CLOSED
      ticket.save

      # Archiving ticket without updating search and central since it calls Lego while creating payload for central
      lego_record = archive_a_ticket(ticket)
      return unless lego_record
      lego_archived_record = Lego::ArchivedRecord.new(entity_id: lego_record.entity_id, data: lego_record.data)

      # Since we stubbed legoRecord find, now adding steps to push to search and central
      archived_entry = Account.current.archived_tickets.find_by(ticket_id: ticket.id)
      archived_ticket = Helpdesk::Archived::Ticket.load_archived_associations(ticket.display_id, archived_entry, lego_record)
      return unless archived_ticket

      archived_ticket.generate_event_id
      archived_ticket.update_archived_es_index
      archived_ticket.push_archival_central_payload
      archived_ticket.update_archived_dependencies
      archived_entry.generate_event_id
      archived_entry.remove_es_document
      # TODO: uncomment the below line after ticket archival migration
      # archived_entry.push_archived_dependencies
      archived_entry.push_ticket_archived_central_payload
    end

    def archive_a_ticket(ticket)
      return if !Account.current.ticket_archival? or ticket.major_incident?
      archive_core = Archive::Core::Ticket.new
      lego_record = archive_core.create_archive_ticket(ticket)
      archive_core.update_archived_flag_for_related_tables(ticket)
      ticket.running_time_sheets.each { |timer| timer.stop_timer }
      archive_core.modify_archive_entity_association(ticket)
      archive_core.delete_entity_from_fs(ticket)
      lego_record
    end
  end
end
