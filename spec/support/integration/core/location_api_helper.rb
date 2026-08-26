# frozen_string_literal: true

require_relative '../base_api_helper'

# Public V2 Locations API helper for request specs.
#
# API base path: /api/v2/locations
module Integration
  module Core
    module LocationApiHelper
      include Integration::BaseApiHelper

      RESOURCE_PATH = '/api/v2/locations'

      # @return [Hash, nil] Parsed JSON body
      def create_location_v2(name:, headers: {})
        post RESOURCE_PATH, params: { name: name }.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # @return [Hash] location hash under 'location' key on success
      def create_location_v2!(name:, headers: {})
        create_location_v2(name: name, headers: headers)
        parse_response_body!(expected_statuses: [200, 201], resource_name: 'location')&.dig('location')
      end
    end
  end
end
