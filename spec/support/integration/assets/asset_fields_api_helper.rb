# frozen_string_literal: true

# Asset Fields API Helper
#
# Provides helper methods for asset type fields private API operations
# used in request specs (type: :request). Wraps endpoints for fetching
# default fields, type-specific fields, impact field, and updating
# default fields via the Freshservice private asset fields API.
#
# API Base Paths:
#   /api/_/asset_types/:asset_type_id/fields   — Fields for a specific asset type
#   /api/_/asset_type_fields                   — Default fields, type fields, impact
#
# Endpoints covered (from asset component routes + freshservice-private.yaml):
#   GET    /api/_/asset_types/:asset_type_id/fields          — List fields for an asset type
#   GET    /api/_/asset_type_fields?field_type=default_fields — List default asset fields
#   GET    /api/_/asset_type_fields?field_type=type_fields    — List type fields (paginated)
#   GET    /api/_/asset_type_fields/edit_default_fields       — Edit default fields config
#   POST   /api/_/asset_type_fields/update_default_fields     — Update default fields
#   GET    /api/_/asset_type_fields/impact                    — Fetch impact field definition
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Asset Fields API', type: :request do
#     include Integration::Assets::AssetFieldsApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists fields for an asset type' do
#       response_data = list_asset_type_fields(asset_type_id: 1, headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(response_data['asset_type_fields']).to be_an(Array)
#     end
#   end

module Integration
  module Assets
    module AssetFieldsApiHelper
      include Integration::BaseApiHelper

      ASSET_TYPES_PATH = '/api/_/asset_types'
      ASSET_TYPE_FIELDS_PATH = '/api/_/asset_type_fields'
      ASSET_TYPE_FIELDS_INDEX_PATH = '/api/_/asset-type-fields'
      # ──────────────────────────────────────────────
      # ASSET TYPE FIELDS (per asset type)
      # ──────────────────────────────────────────────

      # List all fields (default + custom) for a specific asset type.
      #
      # @param asset_type_id [Integer] Asset type ID (required)
      # @param except_cloud_discovery_fields [Boolean, nil] Exclude cloud discovery fields
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_asset_type_fields(asset_type_id:, except_cloud_discovery_fields: nil, headers: {})
        query = compact_params(except_cloud_discovery_fields: except_cloud_discovery_fields)

        get "#{ASSET_TYPES_PATH}/#{asset_type_id}/fields", params: query, headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DEFAULT FIELDS
      # ──────────────────────────────────────────────

      # List default asset fields (field names and labels).
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_default_asset_fields(headers: {})
        get ASSET_TYPE_FIELDS_PATH, params: { field_type: 'default_fields' }, headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # TYPE FIELDS (across all types, paginated)
      # ──────────────────────────────────────────────

      # List all type fields across asset types (paginated).
      #
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Number of records per page
      # @param include_field_name [String, nil] Set to 'true' to include field name in response
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_type_fields(page: nil, per_page: nil, include_field_name: nil, headers: {})
        query = compact_params(
          field_type: 'type_fields',
          page: page,
          per_page: per_page,
          include_field_name: include_field_name
        )

        get ASSET_TYPE_FIELDS_PATH, params: query, headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # EDIT DEFAULT FIELDS
      # ──────────────────────────────────────────────

      # Fetch the editable default fields configuration.
      #
      # @param group_by [String, nil] Group fields (private API only)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def edit_default_asset_fields(group_by: nil, headers: {})
        query = compact_params(group_by: group_by)

        get "#{ASSET_TYPE_FIELDS_PATH}/edit_default_fields", params: query, headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE DEFAULT FIELDS
      # ──────────────────────────────────────────────

      # Update default field settings (required, is_unique, etc.).
      #
      # @param default_fields [Array<Hash>] Array of field configuration hashes.
      #   Each hash should contain:
      #     :name [String] Field name (e.g. 'asset_tag', 'name')
      #     :required [Boolean] Whether the field is required
      #     :is_unique [Boolean] Whether the field must be unique (only for allowed fields)
      #     :prefix [String] Asset tag prefix (only for 'asset_tag' field)
      #     :auto_generate [Boolean] Auto-generate asset tag (only for 'asset_tag' field)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_default_asset_fields(default_fields:, headers: {})
        post "#{ASSET_TYPE_FIELDS_PATH}/update_default_fields",
             params: { asset_type_field: { default_fields: default_fields } }.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # IMPACT
      # ──────────────────────────────────────────────

      # Fetch the impact field definition with its picklist values.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def fetch_impact_field(headers: {})
        get "#{ASSET_TYPE_FIELDS_PATH}/impact", headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DEFAULT FIELDS (index route)
      # ──────────────────────────────────────────────

      # List default asset fields (field names and labels).
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_default_asset_fields_index(headers: {})
        get ASSET_TYPE_FIELDS_INDEX_PATH, params: { field_type: 'default_fields' }, headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # TYPE FIELDS (across all types, paginated)
      # ──────────────────────────────────────────────

      # List all type fields across asset types (paginated).
      #
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Number of records per page
      # @param include_field_name [String, nil] Set to 'true' to include field name in response
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_type_fields_index(page: nil, per_page: nil, include_field_name: nil, headers: {})
        query = compact_params(
          field_type: 'type_fields',
          page: page,
          per_page: per_page,
          include_field_name: include_field_name
        )

        get ASSET_TYPE_FIELDS_INDEX_PATH, params: query, headers: headers

        parse_response_body
      end
    end
  end
end
