# frozen_string_literal: true

require_relative '../base_api_helper'

# Checklist API Helper
#
# Provides helper methods for checklist-related API operations used in
# request specs (type: :request). Covers the channel internal update_checklist
# endpoint, ticket activities (enriched timeline), and audit log fetch.
#
# Endpoint categories covered:
#
#   -- Channel Internal (JWT auth) --
#   PATCH /api/channel/internal/tickets/:ticket_id/requested_items/:id/update_checklist
#
#   -- Private API (cookie auth) --
#   GET /api/_/tickets/:id/activities          (ticket timeline via activity_serv)
#   GET /api/_/audit_logs/fetch                (audit log entries via audit_log_service)
#
# Usage:
#   RSpec.describe 'Checklist API', type: :request do
#     include Integration::Checklist::ChecklistApiHelper
#
#     it 'updates checklist status' do
#       update_requested_item_checklist(
#         ticket_id: 1, requested_item_id: 2,
#         checklist_id: 'chk-abc', checklist_status: 'checklist_matched',
#         headers: auth_headers
#       )
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module Checklist
    module ChecklistApiHelper
      include Integration::BaseApiHelper

      CHANNEL_INTERNAL_PATH = '/api/channel/internal'
      TICKETS_PRIVATE_PATH  = '/api/_/tickets'
      AUDIT_LOGS_PATH       = '/api/_/audit_logs'

      # ════════════════════════════════════════════════════════════════
      #  CHANNEL INTERNAL — UPDATE CHECKLIST
      # ════════════════════════════════════════════════════════════════

      # Update checklist status on a requested item (channel internal JWT auth).
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param requested_item_id [Integer] ID of the requested item
      # @param checklist_id [String, nil] Task-service checklist ID
      # @param checklist_status [String, nil] Status enum value
      # @param headers [Hash] HTTP headers (must include JWT Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def update_requested_item_checklist(ticket_id:, requested_item_id:, headers: {}, checklist_id: nil, checklist_status: nil)
        params = { checklist: compact_params(checklist_id: checklist_id, checklist_status: checklist_status) }
        patch "#{CHANNEL_INTERNAL_PATH}/tickets/#{ticket_id}/requested_items/#{requested_item_id}/update_checklist",
              params: params,
              headers: headers,
              as: :json
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  TICKET ACTIVITIES (Enriched Timeline)
      # ════════════════════════════════════════════════════════════════

      # Fetch ticket activities (enriched timeline via activity_serv).
      #
      # @param ticket_id [Integer] Display ID of the ticket
      # @param start_token [String, nil] Pagination token
      # @param headers [Hash] HTTP headers (must include cookie auth)
      # @return [Hash, nil] Parsed JSON response body
      def get_ticket_activities(ticket_id:, start_token: nil, headers: {})
        query_params = compact_params(start_token: start_token)
        get "#{TICKETS_PRIVATE_PATH}/#{ticket_id}/activities", params: query_params, headers: headers, as: :json
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  AUDIT LOGS
      # ════════════════════════════════════════════════════════════════

      # Fetch audit log entries filtered by type.
      #
      # @param type [String] Audit log entry type (e.g. 'checklist_template')
      # @param from_timestamp [Integer, nil] Start time (unix seconds)
      # @param to_timestamp [Integer, nil] End time (unix seconds)
      # @param headers [Hash] HTTP headers (must include cookie auth)
      # @return [Hash, nil] Parsed JSON response body
      def fetch_audit_logs(type:, from_timestamp: nil, to_timestamp: nil, headers: {})
        query_params = compact_params(type: type, from_timestamp: from_timestamp, to_timestamp: to_timestamp)
        get "#{AUDIT_LOGS_PATH}/fetch", params: query_params, headers: headers, as: :json
        parse_response_body
      end
    end
  end
end
