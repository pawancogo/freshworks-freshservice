# frozen_string_literal: true

module Journeys
  class JourneyDrop < BaseDrop
    def title
      @source.title
    end

    def id
      @source.human_display_id
    end

    def support_portal_url
      "#{Account.current.url_protocol}://#{resolved_host_for_journey_url}/support/journey_requests/#{@source.display_id}"
    end

    def agent_portal_url
      "#{Account.current.url_protocol}://#{resolved_host_for_journey_url}/a/journeys/requests/#{@source.display_id}"
    end

    def group
      @source.group
    end

    def agent
      @source.owner
    end

    def requester
      @source.requester
    end

    def requested_for
      @source.requested_for
    end

    def workspace
      @source.workspace.name
    end

    def creation_date
      in_user_time_zone(@source.created_at)
    end

    def status
      @source.status.tr('_', ' ')
    end

    def unassigned_time
      24
    end

    private

    def resolved_host_for_journey_url
      if Account.current.esm_multiple_portals_itsm?
        WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
          'host',
          @source,
          @context&.registers&.dig(:recipient_host)
        )
      else
        Account.current.host
      end
    end
  end
end
