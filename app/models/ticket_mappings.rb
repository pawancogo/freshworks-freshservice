# frozen_string_literal: true
class TicketMappings < ApplicationRecord
  self.table_name = 'ticket_mappings'

  belongs_to :predecessor_ticket, class_name: 'Helpdesk::Ticket', inverse_of: :predecessor_tickets_mappings
  belongs_to :successor_ticket, class_name: 'Helpdesk::Ticket', inverse_of: :successor_tickets_mappings

  belongs_to :predecessor_archived_ticket, class_name: 'Helpdesk::ArchivedDB::Ticket', inverse_of: :predecessor_tickets_mappings
  belongs_to :successor_archived_tickets, class_name: 'Helpdesk::ArchivedDB::Ticket', foreign_key: 'successor_ticket_id', inverse_of: :successor_tickets_mappings

  belongs_to_account
end
