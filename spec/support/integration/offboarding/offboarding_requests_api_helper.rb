# frozen_string_literal: true

require_relative '../base_api_helper'

module Integration
  module Offboarding
    module OffboardingRequestsApiHelper
      include Integration::BaseApiHelper

      OFFBOARDING_REQUESTS_V2_PATH = '/api/v2/offboarding_requests'
      OFFBOARDING_REQUESTS_PRIVATE_PATH = '/api/_/offboarding_requests'

      # Fetch a single offboarding request (public v2 API).
      #
      # @param display_id [Integer] Offboarding request display id
      # @param headers [Hash] HTTP headers (Authorization required)
      # @return [Hash, nil] Parsed JSON response body
      def get_offboarding_request_v2(display_id:, headers: {})
        get "#{OFFBOARDING_REQUESTS_V2_PATH}/#{display_id}", headers: headers
        parse_response_body
      end

      # List offboarding requests (private API).
      #
      # @param filter_name [String] Filter view name (e.g. 'all')
      # @param headers [Hash] HTTP headers (cookie or Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def list_offboarding_requests(filter_name: 'all', headers: {})
        get OFFBOARDING_REQUESTS_PRIVATE_PATH,
            params: { filter_name: filter_name, version: 'private' },
            headers: headers
        parse_response_body
      end

      # @param body [Hash] List/index API response
      # @param display_id [Integer] Offboarding request display id
      # @return [Hash, nil] Matching offboarding request hash
      def find_offboarding_request_in_index(body, display_id)
        Array(body&.dig('offboarding_requests')).find do |request|
          request['id'].to_i == display_id.to_i || request['display_id'].to_i == display_id.to_i
        end
      end
    end
  end
end
