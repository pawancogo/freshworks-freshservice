# frozen_string_literal: true
module Itil
  class ApprovableValidation < ApiValidation
    validate :validate_archived_ticket
    validate :validate_approvable_deleted, if: -> { errors.blank? }
    validate :validate_approvable_status, if: -> { errors.blank? }

    def initialize(item)
      @item = item
    end

    private

    def validate_approvable_deleted
      errors.add("#{approvable_type}_id", "cannot_perform_action_on_deleted_#{approvable_type}") if @item.deleted?
    end

    def validate_approvable_status
      errors.add("#{approvable_type}_id", "cannot_perform_action_on_closed_#{approvable_type}") if @item.completed?
    end

    def validate_archived_ticket
      errors.add(:ticket_id, :cant_perform_action_on_archived_ticket) if @item.is_a?(Helpdesk::ArchivedDB::Ticket)
    end

    def approvable_type
      @item.class.name.demodulize.downcase
    end
  end
end
