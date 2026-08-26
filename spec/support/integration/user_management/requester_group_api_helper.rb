# frozen_string_literal: true

require_relative '../base_api_helper'

# Requester Group API Helper
#
# Provides helper methods for requester group private API operations
# used in request specs (type: :request). Wraps all CRUD, membership,
# and search endpoints for the Freshservice private requester group API.
#
# API Base Path: /api/_/requester_groups
#
# Endpoints covered:
#   POST   /api/_/requester_groups                                  - Create Requester Group
#   GET    /api/_/requester_groups                                  - List All Requester Groups
#   GET    /api/_/requester_groups/:id                              - View Requester Group
#   PUT    /api/_/requester_groups/:id                              - Update Requester Group (full)
#   PATCH  /api/_/requester_groups/:id                              - Update Requester Group (partial)
#   DELETE /api/_/requester_groups/:id                              - Delete Requester Group
#   POST   /api/_/requester_groups/:id/members/:requester_id       - Add Requester to Group
#   DELETE /api/_/requester_groups/:id/members/:requester_id       - Remove Requester from Group
#   GET    /api/_/requester_groups/:id/members                     - List Group Members
#   GET    /api/_/requester_groups/autocomplete                    - Search Requester Groups
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Requester Group API', type: :request do
#     include Integration::UserManagement::RequesterGroupApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists requester groups' do
#       response_data = list_requester_groups(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(response_data['requester_groups']).to be_an(Array)
#     end
#   end

module Integration
  module UserManagement
    module RequesterGroupApiHelper
      include Integration::BaseApiHelper

      REQUESTER_GROUPS_PATH = '/api/_/requester_groups'

      # ──────────────────────────────────────────────
      # CREATE
      # ──────────────────────────────────────────────

      # Create a new requester group.
      #
      # @param name [String] Name of the requester group (required, 1-255 chars)
      # @param description [String, nil] Description about the requester group
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters to merge into the request body
      # @return [Hash, nil] Parsed JSON response body
      def create_requester_group(name:, description: nil, headers: {}, **extra_params)
        params = compact_params(name: name, description: description).merge(extra_params)

        post REQUESTER_GROUPS_PATH, params: params.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # LIST
      # ──────────────────────────────────────────────

      # List all requester groups with optional pagination and sorting.
      #
      # @param page [Integer, nil] Page number for pagination
      # @param per_page [Integer, nil] Number of results per page
      # @param workspace_id [Integer, nil] Filter by workspace ID
      # @param order_by [String, nil] Field to order by
      # @param order_type [String, nil] Sort direction ('asc' or 'desc')
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_requester_groups(page: nil, per_page: nil, workspace_id: nil,
                                order_by: nil, order_type: nil, headers: {})
        query_params = compact_params(
          page: page,
          per_page: per_page,
          workspace_id: workspace_id,
          order_by: order_by,
          order_type: order_type
        )

        get REQUESTER_GROUPS_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # VIEW
      # ──────────────────────────────────────────────

      # Retrieve a single requester group by ID.
      #
      # @param id [Integer] ID of the requester group to retrieve
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_requester_group(id:, headers: {})
        get "#{REQUESTER_GROUPS_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE (full replacement)
      # ──────────────────────────────────────────────

      # Update an existing requester group via PUT (full replacement).
      #
      # @param id [Integer] ID of the requester group to update
      # @param attrs [Hash] Requester group attributes to set
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_requester_group(id:, headers: {}, **attrs)
        put "#{REQUESTER_GROUPS_PATH}/#{id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE (partial / patch)
      # ──────────────────────────────────────────────

      # Partially update an existing requester group via PATCH.
      #
      # @param id [Integer] ID of the requester group to update
      # @param attrs [Hash] Requester group attributes to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def patch_requester_group(id:, headers: {}, **attrs)
        patch "#{REQUESTER_GROUPS_PATH}/#{id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DELETE
      # ──────────────────────────────────────────────

      # Delete a requester group by ID.
      #
      # @param id [Integer] ID of the requester group to delete
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Response body is empty on successful deletion (204)
      def delete_requester_group(id:, headers: {})
        delete "#{REQUESTER_GROUPS_PATH}/#{id}", headers: headers
        nil
      end

      # ──────────────────────────────────────────────
      # MEMBERS — ADD
      # ──────────────────────────────────────────────

      # Add a requester to a manual requester group.
      #
      # @param id [Integer] ID of the requester group
      # @param requester_id [Integer] ID of the requester to add
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def add_requester_to_group(id:, requester_id:, headers: {})
        post "#{REQUESTER_GROUPS_PATH}/#{id}/members/#{requester_id}", params: {}.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # MEMBERS — REMOVE
      # ──────────────────────────────────────────────

      # Remove a requester from a manual requester group.
      #
      # @param id [Integer] ID of the requester group
      # @param requester_id [Integer] ID of the requester to remove
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Response body is empty on successful removal (204)
      def remove_requester_from_group(id:, requester_id:, headers: {})
        delete "#{REQUESTER_GROUPS_PATH}/#{id}/members/#{requester_id}", headers: headers
        nil
      end

      # ──────────────────────────────────────────────
      # MEMBERS — LIST
      # ──────────────────────────────────────────────

      # List all members of a specific requester group.
      #
      # @param id [Integer] ID of the requester group
      # @param page [Integer, nil] Page number for pagination
      # @param per_page [Integer, nil] Number of results per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with requesters array
      def list_requester_group_members(id:, page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)

        get "#{REQUESTER_GROUPS_PATH}/#{id}/members", params: query_params, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # SEARCH / AUTOCOMPLETE
      # ──────────────────────────────────────────────

      # Search requester groups via autocomplete.
      #
      # @param search [String, nil] Search query string
      # @param workspace_id [Integer, nil] Filter by workspace ID
      # @param workspace_ids [String, nil] Filter by multiple workspace IDs
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with requester_groups array
      def search_requester_groups(search: nil, workspace_id: nil, workspace_ids: nil, headers: {})
        query_params = compact_params(
          search: search,
          workspace_id: workspace_id,
          workspace_ids: workspace_ids
        )

        get "#{REQUESTER_GROUPS_PATH}/autocomplete", params: query_params, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CONVENIENCE / FACTORY METHODS
      # ──────────────────────────────────────────────

      # Build default requester group attributes suitable for creation.
      # Override any key by passing keyword arguments.
      #
      # @param overrides [Hash] Attribute overrides
      # @return [Hash] Requester group attributes hash
      def default_requester_group_attrs(**overrides)
        {
          name: "RequesterGroup #{SecureRandom.hex(4)}",
          description: 'Auto-generated requester group for integration testing'
        }.merge(overrides)
      end

      # Create a requester group and return its parsed data, raising on failure.
      # Useful for setting up test prerequisites.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Requester group attributes (defaults are provided)
      # @return [Hash] The created requester group hash from the response
      # @raise [RuntimeError] If the creation request does not return 200
      def create_requester_group!(headers:, **attrs)
        merged = default_requester_group_attrs(**attrs)
        create_requester_group(name: merged.delete(:name), headers: headers, **merged)
        parse_response_body!(expected_statuses: [200], resource_name: 'requester group')&.dig('requester_group')
      end
    end
  end
end
