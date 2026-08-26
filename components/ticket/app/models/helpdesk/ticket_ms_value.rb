# frozen_string_literal: true
class Helpdesk::TicketMsValue < ApplicationRecord
  self.table_name = 'helpdesk_ticket_ms_values'
  self.primary_key = :id

  belongs_to_account

  delegate :update_es_index, to: :ticket, allow_nil: true
  belongs_to :ticket, class_name: 'Helpdesk::Ticket', foreign_key: 'ticket_id'

  include Itil::MultiSelectModelMethods
end
