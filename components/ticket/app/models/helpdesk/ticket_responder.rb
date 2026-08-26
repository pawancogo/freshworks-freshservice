# frozen_string_literal: true
module Helpdesk
  class TicketResponder < ApplicationRecord
    self.table_name = :helpdesk_ticket_responders
    self.primary_key = :id
    belongs_to_account

    belongs_to :group, class_name: 'Group', foreign_key: :object_id
    belongs_to :user, class_name: 'User', foreign_key: :object_id
    belongs_to :ticket, class_name: 'Helpdesk::Ticket', inverse_of: :ticket_responders
    belongs_to :archive_ticket, class_name: 'Helpdesk::Archived::Ticket', inverse_of: :ticket_responders

    validate :validate_object

    enum object_type: { group: 1, user: 2 }, _suffix: true

    validates_presence_of :account_id, :object_id, :ticket_id, :object_type
    handle_record_not_unique(index: 'index_on_account_id_ticket_id_object_id_and_object_type', message: { column: :taken })

    after_commit :update_ticket_es_index, on: [:create, :destroy]

    def update_ticket_es_index
      ticket.update_es_index(true) if ticket.class.to_s == TicketConstants::HELPDESK_TICKET_MODEL
    end

    private

    def validate_object
      if object_type == 'group'
        errors.add(:object_id, 'Group not found') if Group.find_by(id: object_id, account_id: account_id).nil?
      elsif object_type == 'user'
        user = User.find_by(id: object_id, account_id: account_id)
        errors.add(:object_id, 'User not found') if user.nil? || !user.agent? || user.deleted?
      end
    end
  end
end
