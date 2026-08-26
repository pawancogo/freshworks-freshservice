# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    # Create-SR intent helpers (Slack / MS Teams): COMPLETED action annotation, service_request, ticket lookup.
    module CreateServiceRequestIntentHelper
      def ticket
        @ticket ||= resolve_ticket_from_service_request
      end

      private

      # Final COMPLETED action in multi-step SR flows (e.g. PAUSED then COMPLETED).
      def completed_action_annotation
        annotations.reverse_each.find do |action|
          action[:type].to_s == 'action' && action[:status].to_s.casecmp?('completed')
        end
      end

      # Service request payload from the final COMPLETED action annotation (create-SR intents; Slack / MS Teams).
      def service_request_data
        @service_request_data ||= begin
          body = parse_json_body(completed_action_annotation&.dig(:response, :body))
          data = body&.dig(:output, :result, :service_request)
          data&.with_indifferent_access
        end
      end

      def resolve_ticket_from_service_request
        ticket_id = service_request_data&.dig(:id)
        return nil if ticket_id.blank?

        Account.current.tickets.find_by(display_id: ticket_id)
      end
    end
  end
end
