# frozen_string_literal: true

require_relative '../base_api_helper'

# Asset Assignment History — Public API (v2) Helper
#
# Complements Integration::Assets::AssetAssignmentHistoryApiHelper, which calls the
# private API (`/api/_/assets/...`). This module is for the Freshservice public v2 API only.
#
# Public API Base Path: GET /api/v2/assets/:id/assignment-history
#
# Authentication: use `generate_authorization_header(user)` (v2 Basic Auth), not cookie headers.
#
# Usage:
#   include Integration::Assets::AssetAssignmentHistoryPublicApiHelper
#   json = list_asset_assignment_history_v2(asset_id: id, headers: read_headers)

module Integration
  module Assets
    module AssetAssignmentHistoryPublicApiHelper
      include Integration::BaseApiHelper

      ASSETS_V2_BASE_PATH = '/api/v2/assets'

      # Expected JSON keys for each assignment_history row (v2 public API, asset-centric list).
      V2_ASSIGNMENT_HISTORY_ITEM_FIELD_KEYS = %w[
        id created_at updated_at assigned_on assigned_by assigned_by_name
        unassigned_by unassigned_by_name assigned_by_source unassigned_by_source
        user_id user_name unassigned_on
      ].freeze

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2)
      # ════════════════════════════════════════════════════════════════

      # List assignment history for an asset via GET /api/v2/assets/:id/assignment-history.
      #
      # @return [Hash, nil] Parsed JSON response body
      def list_asset_assignment_history_v2(asset_id:, page: nil, per_page: nil, headers: {})
        query = compact_params(page: page, per_page: per_page)

        get "#{ASSETS_V2_BASE_PATH}/#{asset_id}/assignment-history", params: query, headers: headers

        parse_response_body
      end
    end
  end
end
