# frozen_string_literal: true

require_relative '../base_api_helper'

# Helpdesk Ticket (Oncall) Responders API Helper
#
# Provides helper methods for adding helpdesk ticket responders (oncall responders)
# via the private API, used in request specs (type: :request).
# Controller: Ticket::OncallRespondersController.
#
# API Base Path: /api/_/tickets/:ticket_id/oncall-responders
#
# Endpoints covered:
#   POST /api/_/tickets/:ticket_id/oncall-responders - Add responder groups/users to a ticket
#
# Request body (param root): oncall_responder with group_ids (array) and/or user_ids (array).
#
# Usage:
#   include Integration::Core::TicketResponderApiHelper
#
#   add_ticket_responders(ticket_id: 42, group_ids: [group.id], headers: auth_headers)
#   add_ticket_responders(ticket_id: 42, user_ids: [agent.id], headers: auth_headers)
#
module Integration
  module Core
    module TicketResponderApiHelper
      include Integration::BaseApiHelper

      # Base path for ticket-scoped oncall responders (private API).
      def ticket_oncall_responders_path(ticket_id)
        "/api/_/tickets/#{ticket_id}/oncall-responders"
      end

      # Add oncall responder groups and/or users to a ticket.
      #
      # @param ticket_id [Integer, String] Ticket display_id
      # @param group_ids [Array<Integer>, nil] Agent group ids (oncall groups)
      # @param user_ids [Array<Integer>, nil] User ids (agents)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (e.g. { success: true })
      def add_ticket_responders(ticket_id:, group_ids: nil, user_ids: nil, headers: {})
        body = { oncall_responder: compact_params(group_ids: group_ids, user_ids: user_ids) }
        post ticket_oncall_responders_path(ticket_id),
             params: body.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end
    end
  end
end
