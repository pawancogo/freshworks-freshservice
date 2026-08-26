# frozen_string_literal: true

class Helpdesk::TicketBody < ApplicationRecord
  self.table_name =  :helpdesk_ticket_bodies
  self.primary_key =  :id

  belongs_to_account
  belongs_to :ticket, class_name: 'Helpdesk::Ticket', foreign_key: :ticket_id,  inverse_of: :ticket_body

  scope :default_select, -> {
    select("id, ticket_id, account_id, description, description_html")
  }

  def description=(value)
    self[:description] = value
    self.ticket.description_changed ||= true if self.ticket && self.description_changed?
  end
end
