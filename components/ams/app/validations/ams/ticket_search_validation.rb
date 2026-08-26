# frozen_string_literal: true
module Ams
  class TicketSearchValidation < ApiValidation
    attr_accessor :ticket_type, :search_string
    validates :ticket_type, data_type: { rules: String, required: true }, custom_inclusion: { in: [TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::INCIDENT], TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::MAJOR_INCIDENT]].map(&:to_s) }
    validates :search_string, data_type: { rules: String, allow_nil: false }, custom_length: { minimum: ApiConstants::MIN_SUGGEST_TERM_LENGTH,
      maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
  end
end
