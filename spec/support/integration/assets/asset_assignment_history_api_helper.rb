# frozen_string_literal: true

require_relative '../base_api_helper'

# Asset Assignment History API Helper
#
# Provides helper methods for fetching asset assignment history
# via the Freshservice private API, used in request specs (type: :request).
#
# API Endpoint (from asset component routes + freshservice-private.yaml):
#   GET /api/_/assets/:id/assignment-history   — Fetch assignment history for an asset
#
# The endpoint is served by Asset::AssignmentHistoriesController#assignment_history
# using a route constraint matching module_name /(assets)|(users)/.
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Asset Assignment History API', type: :request do
#     include Integration::Assets::AssetAssignmentHistoryApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists assignment history for an asset' do
#       response_data = list_asset_assignment_history(asset_id: 42, headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(response_data['assignment_history']).to be_an(Array)
#     end
#   end

module Integration
  module Assets
    module AssetAssignmentHistoryApiHelper
      include Integration::BaseApiHelper

      # Fetch assignment history for a specific asset.
      #
      # @param asset_id [Integer] Asset display ID (required)
      # @param page [Integer, nil] Page number for pagination
      # @param per_page [Integer, nil] Number of records per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_asset_assignment_history(asset_id:, page: nil, per_page: nil, headers: {})
        query = compact_params(page: page, per_page: per_page)

        get "/api/_/assets/#{asset_id}/assignment-history", params: query, headers: headers

        parse_response_body
      end
    end
  end
end
