# frozen_string_literal: true

# Asset Type API Helper
#
# Provides helper methods for asset type private API operations
# used in request specs (type: :request). Wraps CRUD, subtypes,
# and list-all endpoints for the Freshservice private asset types API.
#
# API Base Path: /api/_/asset_types
#
# Endpoints covered (from asset component routes + freshservice-private.yaml):
#   POST   /api/_/asset_types                    — Create Asset Type
#   GET    /api/_/asset_types                    — List Asset Types
#   GET    /api/_/asset_types/:id                — View Asset Type
#   PUT    /api/_/asset_types/:id                — Update Asset Type
#   DELETE /api/_/asset_types/:id                — Delete Asset Type
#   GET    /api/_/asset_types/subtypes           — List Subtypes (by ref_id)
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Asset Types API', type: :request do
#     include Integration::Assets::AssetTypeApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists asset types' do
#       response_data = list_asset_types(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(response_data['asset_types']).to be_an(Array)
#     end
#   end

module Integration
  module Assets
    module AssetTypeApiHelper
      include Integration::BaseApiHelper

      ASSET_TYPES_PATH = '/api/_/asset_types'

      # ──────────────────────────────────────────────
      # CREATE
      # ──────────────────────────────────────────────

      # Create a new asset type via the private API.
      #
      # @param name [String] Name of the asset type (required)
      # @param description [String, nil] Description of the asset type
      # @param parent_asset_type_id [Integer, nil] Parent asset type ID for hierarchy
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters to merge into the request body
      # @return [Hash, nil] Parsed JSON response body
      def create_asset_type(name:, description: nil, parent_asset_type_id: nil,
                            headers: {}, **extra_params)
        params = compact_params(
          name: name,
          description: description,
          parent_asset_type_id: parent_asset_type_id
        ).merge(extra_params)

        post ASSET_TYPES_PATH, params: { asset_type: params }.to_json,
                               headers: { 'Content-Type' => 'application/json' }.merge(headers)

        parse_response_body
      end

      # Create an asset type and raise on failure.
      #
      # @see #create_asset_type for parameter details
      # @return [Hash, nil] Parsed JSON response body
      # @raise [RuntimeError] If the response status is not 201
      def create_asset_type!(...)
        create_asset_type(...)
        parse_response_body!(expected_statuses: [201], resource_name: 'asset_type')
      end

      # ──────────────────────────────────────────────
      # READ
      # ──────────────────────────────────────────────

      # List asset types via the private API.
      #
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Number of records per page
      # @param order_by [String, nil] Field to order by (e.g. 'created_at', 'updated_at')
      # @param order_type [String, nil] Order direction ('asc' or 'desc')
      # @param filter [String, nil] Filter mode (e.g. 'list_all' for private API summary)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_asset_types(page: nil, per_page: nil, order_by: nil, order_type: nil,
                           filter: nil, headers: {})
        query = compact_params(
          page: page,
          per_page: per_page,
          order_by: order_by,
          order_type: order_type,
          filter: filter
        )

        get ASSET_TYPES_PATH, params: query, headers: headers

        parse_response_body
      end

      # View a single asset type by ID.
      #
      # @param id [Integer] Asset type ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def view_asset_type(id:, headers: {})
        get "#{ASSET_TYPES_PATH}/#{id}", headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE
      # ──────────────────────────────────────────────

      # Update an existing asset type via the private API.
      #
      # @param id [Integer] Asset type ID
      # @param name [String, nil] Updated name
      # @param description [String, nil] Updated description
      # @param visible [Boolean, nil] Enable/disable the asset type
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters to merge into the request body
      # @return [Hash, nil] Parsed JSON response body
      def update_asset_type(id:, name: nil, description: nil, visible: nil,
                            headers: {}, **extra_params)
        params = compact_params(
          name: name,
          description: description,
          visible: visible
        ).merge(extra_params)

        put "#{ASSET_TYPES_PATH}/#{id}", params: { asset_type: params }.to_json,
                                         headers: { 'Content-Type' => 'application/json' }.merge(headers)

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DELETE
      # ──────────────────────────────────────────────

      # Delete an asset type.
      #
      # @param id [Integer] Asset type ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (nil for 204)
      def delete_asset_type(id:, headers: {})
        delete "#{ASSET_TYPES_PATH}/#{id}", headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # SUBTYPES
      # ──────────────────────────────────────────────

      # List subtypes for a given asset type by ref_id.
      #
      # @param ref_id [String, Integer] The ref_id of the parent asset type
      # @param source [String, nil] Optional source filter (e.g. 'mkp')
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_asset_type_subtypes(ref_id:, source: nil, headers: {})
        query = compact_params(ref_id: ref_id, source: source)

        get "#{ASSET_TYPES_PATH}/subtypes", params: query, headers: headers

        parse_response_body
      end
    end
  end
end
