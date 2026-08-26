# frozen_string_literal: true

require_relative '../base_api_helper'

# Requester (Contact) API Helper
#
# Provides helper methods for requester/contact private API operations
# used in request specs (type: :request). In MSP mode, requesters are
# referred to as "contacts".
#
# API Base Path: /api/_/requesters
#
# Endpoints covered:
#   POST   /api/_/requesters                          - Create Requester (Contact)
#   GET    /api/_/requesters                          - List Requesters
#   GET    /api/_/requesters/:id                      - View Requester
#   PUT    /api/_/requesters/:id                      - Update Requester
#   PATCH  /api/_/requesters/:id                      - Update Requester (partial)
#   DELETE /api/_/requesters/:id                      - Delete Requester
#   PUT    /api/v2/requesters/:id/convert_to_agent    - Convert Requester to Agent
#   PUT    /api/v2/requesters/:id/reactivate          - Reactivate Requester
#   DELETE /api/v2/requesters/:id/forget              - Forget (anonymize) Requester
#   GET    /api/_/requesters/:id/timeline       - Requester activity timeline (private)
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via generate_cookie(user) or generate_authorization_header(user).
#
module Integration
  module UserManagement
    module RequesterApiHelper
      include Integration::BaseApiHelper

      REQUESTERS_PATH = '/api/_/requesters'
      # V2 public API resource (Integration::BaseApiHelper convention)
      RESOURCE_PATH = '/api/v2/requesters'

      # Create a new requester (contact).
      #
      # @param first_name [String] First name (required)
      # @param primary_email [String] Primary email (required)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional api_contact attributes
      # @return [Hash, nil] Parsed JSON response body
      def create_requester(first_name:, primary_email:, headers: {}, **extra_params)
        params = { api_contact: { first_name: first_name, primary_email: primary_email }.merge(extra_params) }
        post REQUESTERS_PATH, params: params.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CONVERT TO AGENT (v2)
      # ──────────────────────────────────────────────

      # Convert a requester to an agent via the public API (v2).
      #
      # @param user_id [Integer] User ID of the requester to convert
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @param occasional [Boolean, nil] Whether the new agent is occasional (default: true)
      # @return [Hash, nil] Parsed JSON response body
      def convert_to_agent_v2(user_id:, headers: {}, occasional: nil)
        payload = {}
        payload[:occasional] = occasional unless occasional.nil?
        put "#{RESOURCE_PATH}/#{user_id}/convert_to_agent", params: payload.to_json, headers: headers
        parse_response_body
      end

      # Create a requester and return the created record, raising on failure.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param first_name [String] First name
      # @param primary_email [String] Primary email
      # @param extra_params [Hash] Additional attributes
      # @return [Hash] The created requester hash
      # @raise [RuntimeError] If creation fails
      def create_requester!(headers:, first_name: "Contact #{SecureRandom.hex(4)}", primary_email: nil, **extra_params)
        email = primary_email || "contact-#{SecureRandom.hex(4)}@example.com"
        create_requester(first_name: first_name, primary_email: email, headers: headers, **extra_params)
        parse_response_body!(expected_statuses: [200, 201], resource_name: 'requester')&.dig('requester')
      end

      # Create a requester via API, activate it, and return the User object ready for auth.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Requester attributes passed to create_requester!
      # @return [User] The activated User object with single_access_token set
      # @raise [RuntimeError] If requester creation or activation fails
      def create_and_activate_requester_user(headers:, **attrs)
        requester_data = create_requester!(headers: headers, **attrs)
        user_id = requester_data['id']

        # Activate and ensure token is set
        user = User.find(user_id)
        user.update_column(:active, true) unless user.active?
        user.reset_single_access_token! if user.single_access_token.blank?

        user
      end

      # --- V2 Public API helpers (/api/v2/requesters) ---
      def create_requester_v2(headers: {}, **params)
        body = { api_contact: params }
        post RESOURCE_PATH, params: body.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      def create_requester_v2!(headers:, **params)
        params[:first_name]    ||= "Requester #{SecureRandom.hex(4)}"
        params[:primary_email] ||= "req-#{SecureRandom.hex(4)}@example.com"
        create_requester_v2(headers: headers, **params)
        parse_response_body!(expected_statuses: [200, 201], resource_name: 'requester')&.dig('requester')
      end

      # Retrieve a single requester by ID via the public API (v2).
      #
      # @param id [Integer] Requester ID
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def get_requester_v2(id:, headers: {})
        get "#{RESOURCE_PATH}/#{id}", headers: headers
        parse_response_body
      end

      def filter_requesters_v2(query:, headers: {})
        get RESOURCE_PATH, params: compact_params(query: query), headers: headers
        parse_response_body
      end

      def view_requester_v2(id:, headers: {})
        get "#{RESOURCE_PATH}/#{id}", headers: headers
        parse_response_body
      end

      def list_requesters_v2(headers: {}, **query_params)
        get RESOURCE_PATH, params: query_params, headers: headers
        parse_response_body
      end

      def update_requester_v2(id:, headers: {}, **params)
        body = { api_contact: params }
        put "#{RESOURCE_PATH}/#{id}", params: body.to_json,
            headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Forget (permanently delete) a requester via the public API (v2).
      # This is a GDPR-style hard delete that removes all requester data.
      #
      # @param id [Integer] Requester ID
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body (nil for 204)
      def forget_requester_v2(id:, headers: {})
        delete "#{RESOURCE_PATH}/#{id}/forget", headers: headers
        parse_response_body
      end

      def delete_requester_v2(id:, headers: {})
        delete "#{RESOURCE_PATH}/#{id}", headers: headers
      end

      def convert_requester_to_agent_v2(id:, headers: {})
        put "#{RESOURCE_PATH}/#{id}/convert_to_agent",
            headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      def reactivate_requester_v2(id:, headers: {})
        put "#{RESOURCE_PATH}/#{id}/reactivate",
            headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      def get_requester_timeline(id:, headers: {}, **query)
        get "#{REQUESTERS_PATH}/#{id}/timeline", params: compact_params(**query), headers: headers
        parse_response_body
      end
    end
  end
end
