# frozen_string_literal: true

module Ticket
  module RouteSuggestionUtility
    class << self
      def irp_suggestion_not_received?(ticket)
        agent_not_present?(ticket) && assignment_policy_present?(ticket) && suggestion_not_received?(ticket)
      end

      private

      def agent_not_present?(ticket)
        ticket.responder_id.nil?
      end

      def assignment_policy_present?(ticket)
        ticket.schema_less_ticket.assignment_policy_id.present?
      end

      def suggestion_not_received?(ticket)
        !ticket.schema_less_ticket.irp_agent_suggestion_applied
      end
    end
  end
end
