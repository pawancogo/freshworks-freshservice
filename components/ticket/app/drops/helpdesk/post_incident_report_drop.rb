# frozen_string_literal: true

module Helpdesk
  class PostIncidentReportDrop < BaseDrop
    include TimeHelperMethods

    def id
      @source.human_display_id  # Returns "PIR-123"
    end

    def title
      @source.subject
    end

    def url
      host, protocol = resolved_host_and_protocol(
        fallback_host: @source.account.host,
        fallback_protocol: @source.account.url_protocol
      )
      "#{protocol}://#{host}/a/tickets/#{@source.ticket.display_id}/post-incident-report"
    end

    def access_url
      return nil if @source.access_token.blank?

      host, protocol = resolved_host_and_protocol(
        fallback_host: @source.account.host,
        fallback_protocol: @source.account.url_protocol
      )
      "#{protocol}://#{host}/shared/post-incident-reports/#{@source.access_token}"
    end

    def created_at
      in_user_time_zone(@source.created_at)
    end

    def created_by
      @source.user.try(:name)
    end

    # Published date - returns updated_at when PIR is published, nil otherwise
    def published_at
      return nil unless @source.published?
      in_user_time_zone(@source.updated_at)
    end

    def major_incident_id
      "MI-#{@source.ticket.display_id}"
    end
  end
end
