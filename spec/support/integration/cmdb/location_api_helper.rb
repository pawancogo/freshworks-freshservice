# frozen_string_literal: true

# Location Public API Helper
#
# Provides helper methods for location public API v2 operations
# used in request specs (type: :request). Wraps CRUD and listing
# endpoints for the Freshservice public locations API.
#
# API Base Path: /api/v2/locations
#
# Endpoints covered:
#   POST   /api/v2/locations           — Create Location
#   GET    /api/v2/locations           — List Locations
#   GET    /api/v2/locations/:id       — View Location
#   PUT    /api/v2/locations/:id       — Update Location
#   DELETE /api/v2/locations/:id       — Delete Location
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_authorization_header(user)`.
#
#   RSpec.describe 'Locations API', type: :request do
#     include Integration::Cmdb::LocationApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:headers) { {} }
#
#     before do
#       make_account_current
#       headers['Authorization'] = generate_authorization_header(user)
#     end
#
#     it 'lists locations' do
#       list_locations
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module Cmdb
    module LocationApiHelper
      include Integration::BaseApiHelper

      LOCATIONS_V2_PATH = '/api/v2/locations'

      # ──────────────────────────────────────────────
      # CREATE
      # ──────────────────────────────────────────────

      # Create a new location via the public API v2.
      #
      # Builds a location payload from the given parameters and POSTs it.
      #
      # @param name [String, nil] Location name (auto-generated if nil)
      # @param parent_location_id [Integer, nil] Parent location ID for hierarchy
      # @param address [Hash, nil] Address hash with keys: line1, line2, city, state, country, zipcode
      # @param contact_name [String, nil] Contact name
      # @param email [String, nil] Contact email
      # @param phone [String, nil] Contact phone
      # @param extra_params [Hash] Additional parameters to merge
      # @return [Hash, nil] Parsed JSON response body
      def create_location(name: nil, parent_location_id: nil, address: nil, contact_name: nil, email: nil, phone: nil, **extra_params)
        params = compact_params(
          name: name.nil? ? "location_integration_#{SecureRandom.hex(6)}" : name,
          parent_location_id: parent_location_id,
          address: address,
          contact_name: contact_name,
          email: email,
          phone: phone
        ).merge(extra_params)

        post LOCATIONS_V2_PATH, params: { api_location: params }.to_json, headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # READ
      # ──────────────────────────────────────────────

      # List all locations.
      #
      # @param per_page [Integer] Number of records per page (default: 100)
      # @param query [String, nil] Filter query string (e.g. "name:'foo'")
      # @return [Hash, nil] Parsed JSON response body
      def list_locations(per_page: 100, query: nil)
        params = compact_params(per_page: per_page, query: query)
        get LOCATIONS_V2_PATH, params: params, headers: headers

        parse_response_body
      end

      # View a single location by ID.
      #
      # @param id [Integer] Location ID
      # @return [Hash, nil] Parsed JSON response body
      def view_location(id:)
        get "#{LOCATIONS_V2_PATH}/#{id}", headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE
      # ──────────────────────────────────────────────

      # Update an existing location via the public API v2.
      #
      # @param id [Integer] Location ID
      # @param name [String, nil] Updated name
      # @param address [Hash, nil] Updated address hash
      # @param parent_location_id [Integer, nil] Updated parent location ID
      # @param contact_name [String, nil] Updated contact name
      # @param email [String, nil] Updated email
      # @param phone [String, nil] Updated phone
      # @param extra_params [Hash] Additional parameters to merge
      # @return [Hash, nil] Parsed JSON response body
      def update_location(id:, name: nil, address: nil, parent_location_id: nil, contact_name: nil, email: nil, phone: nil, **extra_params)
        params = compact_params(
          name: name,
          address: address,
          parent_location_id: parent_location_id,
          contact_name: contact_name,
          email: email,
          phone: phone
        ).merge(extra_params)

        put "#{LOCATIONS_V2_PATH}/#{id}", params: { api_location: params }.to_json, headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DELETE
      # ──────────────────────────────────────────────

      # Delete a location.
      #
      # @param id [Integer] Location ID
      def delete_location(id:)
        delete "#{LOCATIONS_V2_PATH}/#{id}", headers: headers
      end
    end
  end
end
