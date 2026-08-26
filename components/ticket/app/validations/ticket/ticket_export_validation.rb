# frozen_string_literal: true
module Ticket
  class TicketExportValidation < ExportValidation
    attr_accessor :ticket_state_filter
    attr_reader :workspace_id

    validates :ticket_state_filter, data_type: { rules: String, required: true }
    validates :workspace_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true }
  end
end
