# frozen_string_literal: true
module Change
  class TicketValidation < Itil::AssociationValidation
    attr_reader :module_type

    validates :module_type, required: true, custom_inclusion: { in: [Itil::ApiItilConstants::TICKET_TYPE, Itil::ApiItilConstants::TICKET_CAUSE_TYPE] }, on: [:associate, :destroy]
  end
end
