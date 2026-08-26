# frozen_string_literal: true
module Central::Sync::Models
  class TicketField < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'helpdesk_ticket_fields',
            updated_at: 'helpdesk_ticket_fields'
        },
        in: {
            id: 'helpdesk_ticket_fields'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    private

    def association
      :ticket_fields
    end
  end
end
