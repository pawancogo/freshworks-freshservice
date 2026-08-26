# frozen_string_literal: true

require 'cgi'

module IntegrationServices
  module Services
    module A3
      module Portal
        # Calls existing A3 TicketController to update ticket status.
        # Uses: PATCH /ai-apps/api/v1/tickets/status?tenant_ticket_id={ticketId}
        #
        # This reuses the existing A3 endpoint rather than creating a new one,
        # following the same pattern as FeedbackApi.
        class TicketResolve
          include Ams::AgentStudioJwtConcern

          def initialize(a3_ticket_id:, status:)
            @a3_ticket_id = a3_ticket_id
            @status = status
            @account = Account.current
            @current_user = User.current
          end

          def call
            http_call
          end

          private

          def http_call
            Rails.logger.info "A3::Portal::TicketResolve request: url=#{url}, payload=#{payload.to_json}"
            VirtualAgent::A3Proxy.new(
              request_method: :patch,
              url: url,
              headers: headers,
              body: payload.to_json,
              handler_type: :a3
            ).call
          rescue StandardError => e
            Rails.logger.error "A3::Portal::TicketResolve failed: error=#{e.message}, ticket_id=#{@a3_ticket_id}"
            raise
          end

          def url
            "#{configs[:host]}/ai-apps/api/v1/tickets/status?tenant_ticket_id=#{CGI.escape(@a3_ticket_id.to_s)}"
          end

          def payload
            { status: @status }
          end

          def configs
            SERVICE_BOT_CONFIG[:ai_agent_studio]
          end
        end
      end
    end
  end
end
