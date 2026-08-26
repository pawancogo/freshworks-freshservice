
# frozen_string_literal: true

module Central::Sync::Models
  class TicketStatus < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'helpdesk_ticket_statuses',
        updated_at: 'helpdesk_ticket_statuses'
      },
      in: {
        id: 'helpdesk_ticket_statuses',
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    private

    def association
      :ticket_statuses
    end
  end
end
