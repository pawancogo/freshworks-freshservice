# frozen_string_literal: true
class Helpdesk::ResolutionNotes < ApplicationRecord
  self.table_name =  :helpdesk_resolution_notes
  self.primary_key = :id

  belongs_to_account
  belongs_to :ticket, class_name: 'Helpdesk::Ticket', foreign_key: :ticket_id,  inverse_of: :resolution_notes
  belongs_to :user, class_name: 'User'

  scope :default_select, -> {
    select("id, account_id, notes, notes_html, ticket_id, user_id, created_at, updated_at")
  }

  alias_attribute :resolution_notes_data, :notes
end