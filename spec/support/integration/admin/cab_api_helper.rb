# frozen_string_literal: true

module Integration
  module Admin
    module CabApiHelper

      CAB_PATH = '/api/v2/cabs'

      # ════════════════════════════════════════════════════════════════
      #  CREATE
      # ════════════════════════════════════════════════════════════════

      # Create a CAB via POST /api/v2/cabs and return the parsed response body.
      # Does NOT assert status — use create_cab_via_api! for fail-fast setup.
      #
      # @param admin_user [User] User to add as member (and for auth context)
      # @param headers [Hash] Request headers with Authorization
      # @param name [String, nil] CAB name (default: unique name)
      # @param description [String, nil] CAB description
      # @param add_members [Array<Integer>, nil] User IDs to add (default: [admin_user.id])
      # @return [Hash, nil] Parsed JSON response body
      def create_cab_via_api(admin_user:, headers:, name: nil, description: nil, add_members: nil)
        payload = {
          api_cab: {
            name: name || "CAB_integration_#{SecureRandom.hex(6)}",
            description: description || 'CAB for integration tests',
            add_members: add_members || [admin_user.id]
          }
        }
        post CAB_PATH, params: payload.to_json, headers: headers
        parse_response_body
      end

      # Create a CAB and raise on failure. Returns the 'cab' hash.
      #
      # @param (see #create_cab_via_api)
      # @return [Hash] The 'cab' hash from the JSON response
      # @raise [RSpec::Expectations::ExpectationNotMetError] if response is not 200
      def create_cab_via_api!(admin_user:, headers:, name: nil, description: nil, add_members: nil)
        create_cab_via_api(admin_user: admin_user, headers: headers, name: name,
                           description: description, add_members: add_members)
        expect(response).to have_http_status(:ok), -> { "Create CAB failed: #{response.body}" }
        JSON.parse(response.body)['cab']
      end
    end
  end
end
