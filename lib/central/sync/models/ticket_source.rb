# frozen_string_literal: true

module Central::Sync::Models
  class TicketSource < Source

    private

    def association
      :ticket_sources
    end
  end
end
