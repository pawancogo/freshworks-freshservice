# frozen_string_literal: true

# Central Sync Spec Helper
#
# Provides host resolution and API helper methods for request specs that hit
# POST /api/_/central/sync/:model.
# The Central sync route is constrained to the freshops subdomain; use this helper so the
# request host satisfies the constraint.
#
# @see config/routes/api/routes.rb (central_private_routes constraint)
#
module Integration
  module Cmdb
    module CentralSyncSpecHelper
      include Integration::BaseApiHelper

      APPLICATION_CATEGORY_SYNC_PATH = '/api/_/central/sync/application_category'

      # ════════════════════════════════════════════════════════════════════
      # HOST
      # ════════════════════════════════════════════════════════════════════

      # Host string for requests to /api/_/central/sync/:model (freshops subdomain + base domain).
      #
      # Call host! central_sync_host in a before block so the route constraint matches.
      # Uses AppConfig/PodConfig with fallbacks when CURRENT_POD or config keys are missing.
      #
      # @return [String] Host suitable for host! (e.g. "localhost.freshgenie.com")
      def central_sync_host
        subdomain = AppConfig.dig(:freshops_subdomain, PodConfig['CURRENT_POD']) ||
                    AppConfig['freshops_subdomain']&.values&.first ||
                    'localhost'
        base = AppConfig.dig('base_domain', Rails.env) || 'freshgenie.com'
        "#{subdomain}.#{base}"
      end

      # ════════════════════════════════════════════════════════════════════
      # PAYLOAD BUILDERS
      # ════════════════════════════════════════════════════════════════════

      # Build a payload for the application_category sync endpoint.
      #
      # @param account_id [Integer] Account ID
      # @param date_field [Symbol] :created_at or :updated_at
      # @param start_time [Time] Start of the date range
      # @param end_time [Time] End of the date range
      # @param meta [String] Meta value (default: 'analytics')
      # @return [Hash] Payload hash ready for JSON serialization
      def build_sync_payload(account_id:, date_field:, start_time:, end_time:, meta: 'analytics')
        {
          account_id: account_id,
          meta: meta,
          date_field => { start: start_time.iso8601, end: end_time.iso8601 }
        }
      end

      # ════════════════════════════════════════════════════════════════════
      # API CALLS
      # ════════════════════════════════════════════════════════════════════

      # POST to the application_category sync endpoint.
      #
      # @param payload [Hash] Request payload
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def post_application_category_sync(payload, headers:)
        post APPLICATION_CATEGORY_SYNC_PATH, params: payload.to_json, headers: headers
        parse_response_body
      end
    end
  end
end
