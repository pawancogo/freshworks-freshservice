# frozen_string_literal: true

module Itil
  # Liquid drop for JourneyRequestActivity when used as the "task" placeholder in approval emails.
  class JourneyRequestActivityDrop < BaseDrop
    def id
      @source.display_id
    end

    def name
      @source.name
    end

    def title
      @source.title
    end

    def description
      @source.title
    end

    def url
      support_portal_url
    end

    def support_portal_url
      host = resolved_host_for_journey_url
      "#{Account.current.url_protocol}://#{host}/support/journey_requests/#{@source.journey_request_id}"
    end

    def agent_portal_url
      host = resolved_host_for_journey_url
      "#{Account.current.url_protocol}://#{host}/a/journeys/requests/#{@source.journey_request_id}"
    end

    def due_date
      @source.due_date
    end

    def status
      @source.status&.tr('_', ' ')
    end

    def agent
      {}
    end

    def journey
      @source.journey
    end

    private

    # Same host resolution as +Journeys::JourneyDrop+ (multi-portal ITSM uses +recipient_host+ from template registers).
    def resolved_host_for_journey_url
      if Account.current.esm_multiple_portals_itsm?
        WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
          'host',
          @source,
          @context.registers&.dig(:recipient_host)
        )
      else
        Account.current.host
      end
    end
  end
end
