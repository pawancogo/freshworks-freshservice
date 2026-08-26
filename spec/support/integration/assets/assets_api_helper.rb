# frozen_string_literal: true

require_relative '../base_api_helper'

# Assets API Helper
#
# Provides helper methods for asset (config item) private API operations
# used in request specs (type: :request). Wraps CRUD, search, state,
# hierarchy, restore, and delete-forever endpoints for the Freshservice
# private assets API.
#
# API Base Path: /api/_/assets
#
# Endpoints covered (from asset component routes + freshservice-private.yaml):
#   POST   /api/_/assets                         — Create Asset
#   GET    /api/_/assets                         — List Assets
#   GET    /api/_/assets/:id                     — View Asset
#   PUT    /api/_/assets/:id                     — Update Asset
#   DELETE /api/_/assets/:id                     — Delete Asset (soft delete)
#   PUT    /api/_/assets/:id/restore             — Restore Asset
#   PUT    /api/_/assets/:id/delete_forever      — Permanently Delete Asset
#   GET    /api/_/assets/search                  — Search Assets
#   GET    /api/_/assets/states                  — Fetch Asset States
#   GET    /api/_/assets/hierarchy               — Fetch Asset Hierarchy
#   GET    /api/_/assets/:id/requests            — View Asset Requests
#   GET    /api/_/assets/:id/components          — View Asset Components
#   GET    /api/_/assets/:id/contracts           — View Asset Contracts
#   GET    /api/_/assets/:id/activities          — View Asset Activities
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Assets API', type: :request do
#     include Integration::Assets::AssetsApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists assets' do
#       response_data = list_assets(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(response_data['assets']).to be_an(Array)
#     end
#   end

module Integration
  module Assets
    module AssetsApiHelper
      include Integration::BaseApiHelper

      ASSETS_PATH = '/api/_/assets'
      ASSETS_V2_PATH = '/api/v2/assets'

      # Allowed query params for GET /api/_/assets/search (matches Asset::SearchAssets::AUTOCOMPLETE_SEARCH_PARAMS).
      SEARCH_ASSETS_PARAMS = %i[q page per_page ci_type_id qf ids_to_exclude usage_type trashed sort_order].freeze

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2)
      # ════════════════════════════════════════════════════════════════

      # Create an asset via the public API (v2).
      #
      # @param params [Hash] Asset attributes hash (sent as JSON body)
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def create_asset_v2(params:, headers: {})
        post ASSETS_V2_PATH, params: params.to_json,
                             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # View a single asset by display ID via the public API (v2).
      #
      # @param display_id [Integer] Asset display ID
      # @param include_param [String, nil] Sideload associations (e.g. 'type_fields')
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def view_asset_v2(display_id:, include_param: nil, headers: {})
        query = include_param ? { include: include_param } : {}
        get "#{ASSETS_V2_PATH}/#{display_id}", params: query, headers: headers
        parse_response_body
      end

      # List assets via the public API (v2).
      #
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def list_assets_v2(headers: {})
        get ASSETS_V2_PATH, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CREATE
      # ──────────────────────────────────────────────

      # Create a new asset via the private API.
      #
      # @param name [String] Name of the asset (required)
      # @param asset_type_id [Integer] ID of the asset type (required)
      # @param description [String, nil] Description of the asset
      # @param impact [String, nil] Business impact (e.g. 'low', 'medium', 'high')
      # @param usage_type [String, nil] Usage type (e.g. 'permanent', 'loaner')
      # @param asset_tag [String, nil] Asset tag
      # @param user_id [Integer, nil] ID of the user assigned to the asset
      # @param department_id [Integer, nil] Department ID
      # @param location_id [Integer, nil] Location ID
      # @param agent_id [Integer, nil] Managed-by agent ID
      # @param group_id [Integer, nil] Managed-by group ID
      # @param assigned_on [String, nil] Assignment date (ISO 8601)
      # @param end_of_life [String, nil] End-of-life date (ISO 8601)
      # @param type_fields [Hash, nil] Custom type-specific field values
      # @param workspace_id [Integer, nil] Workspace ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters to merge into the request body
      # @return [Hash, nil] Parsed JSON response body
      def create_asset(name:, asset_type_id:, description: nil, impact: nil, usage_type: nil,
                       asset_tag: nil, user_id: nil, department_id: nil, location_id: nil,
                       agent_id: nil, group_id: nil, assigned_on: nil, end_of_life: nil,
                       type_fields: nil, workspace_id: nil, headers: {}, **extra_params)
        params = compact_params(
          name: name,
          asset_type_id: asset_type_id,
          description: description,
          impact: impact,
          usage_type: usage_type,
          asset_tag: asset_tag,
          user_id: user_id,
          department_id: department_id,
          location_id: location_id,
          agent_id: agent_id,
          group_id: group_id,
          assigned_on: assigned_on,
          end_of_life: end_of_life,
          type_fields: type_fields,
          workspace_id: workspace_id
        ).merge(extra_params)

        post ASSETS_PATH, params: { asset: params }.to_json,
                          headers: { 'Content-Type' => 'application/json' }.merge(headers)

        parse_response_body
      end

      # Create an asset and raise on failure.
      #
      # @see #create_asset for parameter details
      # @return [Hash, nil] Parsed JSON response body
      # @raise [RuntimeError] If the response status is not 201
      def create_asset!(...)
        create_asset(...)
        parse_response_body!(expected_statuses: [201], resource_name: 'asset')
      end

      # Create a new asset with level_field_attributes (type-specific fields such as product, asset_state).
      # Use this when the asset type requires product/asset_state or other level fields; the API expects
      # these under the key +level_field_attributes+, not +type_fields+.
      #
      # @param name [String] Name of the asset (required)
      # @param asset_type_id [Integer] ID of the asset type (required)
      # @param level_field_attributes [Hash] Type-specific field values (e.g. +"product_56" => id, "asset_state_56" => "In Use"+)
      # @param department_id [Integer, nil] Department ID
      # @param group_id [Integer, nil] Managed-by group ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters to merge into the request body
      # @return [Hash, nil] Parsed JSON response body
      def create_asset_with_level_fields(name:, asset_type_id:, level_field_attributes:, department_id: nil, group_id: nil, headers: {}, **extra_params)
        params = compact_params(
          name: name,
          asset_type_id: asset_type_id,
          department_id: department_id,
          group_id: group_id
        ).merge(extra_params)
        params[:level_field_attributes] = level_field_attributes

        post ASSETS_PATH, params: { asset: params }.to_json,
                          headers: { 'Content-Type' => 'application/json' }.merge(headers)

        parse_response_body
      end

      # Create a new asset via the public API v2.
      #
      # Uses Basic Auth (Authorization header) instead of cookie auth.
      # Accepts the same public-facing field names as the v2 API docs
      # (asset_type_id, type_fields, etc.).
      #
      # @param name [String] Name of the asset (required)
      # @param asset_type_id [Integer] ID of the asset type (required)
      # @param description [String, nil] Description of the asset
      # @param impact [String, nil] Business impact
      # @param usage_type [String, nil] Usage type
      # @param asset_tag [String, nil] Asset tag
      # @param user_id [Integer, nil] Assigned user ID
      # @param department_id [Integer, nil] Department ID
      # @param location_id [Integer, nil] Location ID
      # @param agent_id [Integer, nil] Managed-by agent ID
      # @param group_id [Integer, nil] Managed-by group ID
      # @param assigned_on [String, nil] Assignment date (ISO 8601)
      # @param end_of_life [String, nil] End-of-life date (ISO 8601)
      # @param type_fields [Hash, nil] Custom type-specific field values
      # @param workspace_id [Integer, nil] Workspace ID
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @param extra_params [Hash] Additional parameters
      # @return [Hash, nil] Parsed JSON response body
      def create_asset_v2(name:, asset_type_id:, description: nil, impact: nil, usage_type: nil,
                          asset_tag: nil, user_id: nil, department_id: nil, location_id: nil,
                          agent_id: nil, group_id: nil, assigned_on: nil, end_of_life: nil,
                          type_fields: nil, workspace_id: nil, headers: {}, **extra_params)
        params = compact_params(
          name: name,
          asset_type_id: asset_type_id,
          description: description,
          impact: impact,
          usage_type: usage_type,
          asset_tag: asset_tag,
          user_id: user_id,
          department_id: department_id,
          location_id: location_id,
          agent_id: agent_id,
          group_id: group_id,
          assigned_on: assigned_on,
          end_of_life: end_of_life,
          type_fields: type_fields,
          workspace_id: workspace_id
        ).merge(extra_params)

        post ASSETS_V2_PATH, params: { asset: params }.to_json,
                             headers: { 'Content-Type' => 'application/json' }.merge(headers)

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # READ
      # ──────────────────────────────────────────────

      # List assets via the private API.
      #
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Number of records per page
      # @param order_by [String, nil] Field to order by (e.g. 'created_at', 'updated_at')
      # @param order_type [String, nil] Order direction ('asc' or 'desc')
      # @param filter [String, nil] Filter expression (e.g. '"asset_type_id:123"')
      # @param search [String, nil] Search expression
      # @param include [String, nil] Sideload associations (e.g. 'type_fields')
      # @param trashed [String, nil] Whether to include trashed items ('true'/'false')
      # @param workspace_id [Integer, nil] Workspace ID filter
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_assets(page: nil, per_page: nil, order_by: nil, order_type: nil,
                      filter: nil, search: nil, include: nil, trashed: nil,
                      workspace_id: nil, headers: {})
        query = compact_params(
          page: page,
          per_page: per_page,
          order_by: order_by,
          order_type: order_type,
          filter: filter,
          search: search,
          include: include,
          trashed: trashed,
          workspace_id: workspace_id
        )

        get ASSETS_PATH, params: query, headers: headers

        parse_response_body
      end

      # List assets via the v2 API.
      #
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Number of records per page
      # @param trashed [String, nil] Whether to include trashed items ('true'/'false')
      # @param workspace_id [Integer, nil] Workspace ID filter
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def list_assets_v2(page: nil, per_page: nil, trashed: nil, workspace_id: nil, headers: {})
        query = compact_params(
          page: page,
          per_page: per_page,
          trashed: trashed,
          workspace_id: workspace_id
        )

        get ASSETS_V2_PATH, params: query, headers: headers

        parse_response_body
      end

      # View a single asset by display ID.
      #
      # @param display_id [Integer] Asset display ID
      # @param include [String, nil] Sideload associations (e.g. 'type_fields')
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def view_asset(display_id:, include: nil, headers: {})
        query = compact_params(include: include)

        get "#{ASSETS_PATH}/#{display_id}", params: query, headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE
      # ──────────────────────────────────────────────

      # Update an existing asset via the private API.
      #
      # @param display_id [Integer] Asset display ID
      # @param name [String, nil] Updated name
      # @param description [String, nil] Updated description
      # @param impact [String, nil] Updated business impact
      # @param usage_type [String, nil] Updated usage type
      # @param asset_tag [String, nil] Updated asset tag
      # @param asset_type_id [Integer, nil] Updated asset type ID
      # @param user_id [Integer, nil] Updated assigned user ID
      # @param department_id [Integer, nil] Updated department ID
      # @param location_id [Integer, nil] Updated location ID
      # @param agent_id [Integer, nil] Updated managed-by agent ID
      # @param group_id [Integer, nil] Updated managed-by group ID
      # @param assigned_on [String, nil] Updated assignment date
      # @param end_of_life [String, nil] Updated end-of-life date
      # @param type_fields [Hash, nil] Updated custom type-specific field values
      # @param workspace_id [Integer, nil] Workspace ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters to merge into the request body
      # @return [Hash, nil] Parsed JSON response body
      def update_asset(display_id:, name: nil, description: nil, impact: nil, usage_type: nil,
                       asset_tag: nil, asset_type_id: nil, user_id: nil, department_id: nil,
                       location_id: nil, agent_id: nil, group_id: nil, assigned_on: nil,
                       end_of_life: nil, type_fields: nil, workspace_id: nil,
                       headers: {}, **extra_params)
        params = compact_params(
          name: name,
          description: description,
          impact: impact,
          usage_type: usage_type,
          asset_tag: asset_tag,
          asset_type_id: asset_type_id,
          user_id: user_id,
          department_id: department_id,
          location_id: location_id,
          agent_id: agent_id,
          group_id: group_id,
          assigned_on: assigned_on,
          end_of_life: end_of_life,
          type_fields: type_fields,
          workspace_id: workspace_id
        ).merge(extra_params)

        put "#{ASSETS_PATH}/#{display_id}", params: { asset: params }.to_json,
                                            headers: { 'Content-Type' => 'application/json' }.merge(headers)

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DELETE
      # ──────────────────────────────────────────────

      # Soft-delete an asset (moves to trash).
      #
      # @param display_id [Integer] Asset display ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (nil for 204)
      def delete_asset(display_id:, headers: {})
        delete "#{ASSETS_PATH}/#{display_id}", headers: headers

        parse_response_body
      end

      # Soft-delete an asset (moves to trash) via the v2 API.
      #
      # @param display_id [Integer] Asset display ID
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body (nil for 204)
      def delete_asset_v2(display_id:, headers: {})
        delete "#{ASSETS_V2_PATH}/#{display_id}", headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # RESTORE
      # ──────────────────────────────────────────────

      # Restore a soft-deleted asset from trash.
      #
      # @param display_id [Integer] Asset display ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (nil for 204)
      def restore_asset(display_id:, headers: {})
        put "#{ASSETS_PATH}/#{display_id}/restore", headers: headers

        parse_response_body
      end

      # Restore a soft-deleted asset from trash via the v2 API.
      #
      # @param display_id [Integer] Asset display ID
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body (nil for 204)
      def restore_asset_v2(display_id:, headers: {})
        put "#{ASSETS_V2_PATH}/#{display_id}/restore", headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DELETE FOREVER
      # ──────────────────────────────────────────────

      # Permanently delete an asset.
      #
      # @param display_id [Integer] Asset display ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (nil for 204)
      def delete_asset_forever(display_id:, headers: {})
        put "#{ASSETS_PATH}/#{display_id}/delete_forever", headers: headers

        parse_response_body
      end

      # Permanently delete an asset via the v2 API.
      #
      # @param display_id [Integer] Asset display ID
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body (nil for 204)
      def delete_asset_forever_v2(display_id:, headers: {})
        put "#{ASSETS_V2_PATH}/#{display_id}/delete_forever", headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # SEARCH
      # ──────────────────────────────────────────────

      # Search assets via the private API.
      #
      # @param q [String, nil] Search query string
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Number of records per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional query parameters
      # @return [Hash, nil] Parsed JSON response body
      def search_assets(query: nil, page: nil, per_page: nil, headers: {}, **extra_params)
        base_params = compact_params(q: query, page: page, per_page: per_page)
        query_params = base_params.merge(extra_params.slice(*SEARCH_ASSETS_PARAMS))
        sanitized_headers = headers.except('Content-Type', :'Content-Type', 'CONTENT_TYPE')
        get "#{ASSETS_PATH}/search", params: query_params, headers: sanitized_headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # SETUP / TEST DATA
      # ──────────────────────────────────────────────

      # Create a CI type for the account (for integration test setup).
      # Use when specs need an asset type for filtering, search, or creating assets.
      #
      # @param account [Account] Account to create the CI type for
      # @param label [String, nil] Optional label (default: "TestType" + random hex)
      # @param description [String, nil] Optional description (default: 'For asset search spec')
      # @param parent_ci_type [Integer, nil] Parent CI type ID (for sub-types)
      # @param parent_id [Integer, nil] Parent record ID (for sub-types)
      # @param is_default [Integer] Default 0
      # @return [Cmdb::CiType] The created CI type
      def create_ci_type_for_account(account, label: nil, description: 'For asset search spec',
                                     parent_ci_type: nil, parent_id: nil, is_default: 0)
        attrs = {
          label: label || "TestType #{SecureRandom.hex(4)}",
          description: description,
          is_default: is_default
        }
        attrs[:parent_ci_type] = parent_ci_type if parent_ci_type
        attrs[:parent_id] = parent_id if parent_id
        account.ci_types.create!(attrs)
      end

      # Create a list of config items (assets) for the account and CI type (for integration test setup).
      # Ensures cmdb_ci_level_0_fields exists for each config item when blank.
      #
      # @param account [Account] Account to create assets for
      # @param ci_type [Cmdb::CiType] CI type for the assets
      # @param count [Integer] Number of assets to create
      # @param name_prefix [String] Prefix for asset names (default: "Asset Search")
      # @return [Array<Cmdb::ConfigItem>] The created config items
      def create_list_of_assets(account, ci_type, count, name_prefix: 'Asset Search')
        Array.new(count) do |i|
          ci = account.config_items.create!(
            name: "#{name_prefix} #{i} #{SecureRandom.hex(2)}",
            ci_type_id: ci_type.id,
            impact: 1,
            deleted: false,
            trashed: false,
            disabled: false
          )
          create(:cmdb_ci_level_0_fields, config_item_id: ci.id, account_id: account.id) if ci.cmdb_ci_level_0_field.blank?
          ci
        end
      end

      # ──────────────────────────────────────────────
      # STATES
      # ──────────────────────────────────────────────

      # Fetch all asset states.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_asset_states(headers: {})
        get "#{ASSETS_PATH}/states", headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # HIERARCHY
      # ──────────────────────────────────────────────

      # Fetch asset hierarchy for a given asset type.
      #
      # @param asset_type_id [Integer] Asset type ID
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Number of records per page
      # @param order_by [String, nil] Field to order by
      # @param order_type [String, nil] Order direction
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_asset_hierarchy(asset_type_id:, page: nil, per_page: nil,
                               order_by: nil, order_type: nil, headers: {})
        query = compact_params(
          asset_type_id: asset_type_id,
          page: page,
          per_page: per_page,
          order_by: order_by,
          order_type: order_type
        )

        get "#{ASSETS_PATH}/hierarchy", params: query, headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # REQUESTS (associated tickets/changes)
      # ──────────────────────────────────────────────

      # Fetch requests associated with an asset.
      #
      # @param display_id [Integer] Asset display ID
      # @param request_type [String, nil] Filter by request type (e.g. 'tickets', 'changes')
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Number of records per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_asset_requests(display_id:, request_type: nil, page: nil, per_page: nil, headers: {})
        query = compact_params(request_type: request_type, page: page, per_page: per_page)

        get "#{ASSETS_PATH}/#{display_id}/requests", params: query, headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # COMPONENTS
      # ──────────────────────────────────────────────

      # Fetch components associated with an asset.
      #
      # @param display_id [Integer] Asset display ID
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Number of records per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_asset_components(display_id:, page: nil, per_page: nil, headers: {})
        query = compact_params(page: page, per_page: per_page)

        get "#{ASSETS_PATH}/#{display_id}/components", params: query, headers: headers

        parse_response_body
      end

      # Create a component on an asset via the v2 API.
      #
      # @param display_id [Integer] Asset display ID
      # @param component_type [String] Component type label (e.g. 'Processor', 'Memory')
      # @param component_data [Array<Hash>] Array of component data entries
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def create_asset_component_v2(display_id:, component_type:, component_data:, headers: {})
        payload = { asset: { component_type: component_type, component_data: component_data } }

        post "#{ASSETS_V2_PATH}/#{display_id}/components",
             params: payload.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)

        parse_response_body
      end

      # Create a component on an asset (e.g. Processor, Memory).
      #
      # @param display_id [Integer] Asset display ID
      # @param component_type [String] Component type label (e.g. 'Processor', 'Memory')
      # @param component_data [Array<Hash>] Array of one or more data hashes for the component type
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def create_asset_component(display_id:, component_type:, component_data:, headers: {})
        body = { asset: { component_type: component_type, component_data: component_data } }
        post "#{ASSETS_PATH}/#{display_id}/components", params: body.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)

        parse_response_body
      end

      # Update a component on an asset via the v2 API.
      #
      # @param display_id [Integer] Asset display ID
      # @param component_id [Integer] Component ID
      # @param component_data [Array<Hash>] Updated component data entries
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def update_asset_component_v2(display_id:, component_id:, component_data:, headers: {})
        payload = { asset: { component_data: component_data } }

        put "#{ASSETS_V2_PATH}/#{display_id}/components/#{component_id}",
            params: payload.to_json,
            headers: { 'Content-Type' => 'application/json' }.merge(headers)

        parse_response_body
      end

      # Update an existing component on an asset.
      #
      # @param display_id [Integer] Asset display ID
      # @param component_id [Integer] Component ID to update
      # @param component_data [Array<Hash>] Array of one or more updated data hashes
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_asset_component(display_id:, component_id:, component_data:, headers: {})
        body = { asset: { component_data: component_data } }
        put "#{ASSETS_PATH}/#{display_id}/components/#{component_id}", params: body.to_json,
            headers: { 'Content-Type' => 'application/json' }.merge(headers)

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CONTRACTS
      # ──────────────────────────────────────────────

      # Fetch contracts associated with an asset.
      #
      # @param display_id [Integer] Asset display ID
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Number of records per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_asset_contracts(display_id:, page: nil, per_page: nil, headers: {})
        query = compact_params(page: page, per_page: per_page)

        get "#{ASSETS_PATH}/#{display_id}/contracts", params: query, headers: headers

        parse_response_body
      end

      # ──────────────────────────────────────────────
      # ACTIVITIES
      # ──────────────────────────────────────────────

      # Fetch activities for an asset.
      #
      # @param display_id [Integer] Asset display ID
      # @param start_token [String, nil] Token for pagination of activities
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_asset_activities(display_id:, start_token: nil, headers: {})
        query = compact_params(start_token: start_token)

        get "#{ASSETS_PATH}/#{display_id}/activities", params: query, headers: headers

        parse_response_body
      end
    end
  end
end
