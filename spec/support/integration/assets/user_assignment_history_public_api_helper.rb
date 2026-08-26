# frozen_string_literal: true

require_relative '../base_api_helper'

# User Assignment History — Public API (v2) Helper
#
# Complements Integration::Assets::UserAssignmentHistoryApiHelper, which calls the
# private API (`/api/_/users/...`). This module is for the Freshservice public v2 API only.
#
# Public API Base Path: GET /api/v2/users/:id/assignment-history
#
# Authentication: use `generate_authorization_header(user)` (v2 Basic Auth), not cookie headers.
#
# Usage:
#   include Integration::Assets::UserAssignmentHistoryPublicApiHelper
#   json = list_user_assignment_history_v2(user_id: id, headers: read_headers)

module Integration
  module Assets
    module UserAssignmentHistoryPublicApiHelper
      include Integration::BaseApiHelper

      USERS_V2_BASE_PATH = '/api/v2/users'

      # Expected JSON keys for each assignment_history row (v2 public API, user-centric list).
      V2_ASSIGNMENT_HISTORY_ITEM_FIELD_KEYS = %w[
        id created_at updated_at assigned_on assigned_by assigned_by_name
        unassigned_by unassigned_by_name assigned_by_source unassigned_by_source
        asset_name managed_by_name managed_by_id asset_id unassigned_on
      ].freeze

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2)
      # ════════════════════════════════════════════════════════════════

      # List assignment history for a user via GET /api/v2/users/:id/assignment-history.
      #
      # @return [Hash, nil] Parsed JSON response body
      def list_user_assignment_history_v2(user_id:, page: nil, per_page: nil, headers: {})
        query = compact_params(page: page, per_page: per_page)

        get "#{USERS_V2_BASE_PATH}/#{user_id}/assignment-history", params: query, headers: headers

        parse_response_body
      end
    end
  end
end
