# frozen_string_literal: true

require_relative '../base_api_helper'

# Service Catalog API Helper
#
# Provides helper methods for service catalog API operations used in
# request specs (type: :request). Combines both the public v2 API and
# the private API for extended functionality.
#
# Public API Base Paths:
#   /api/v2/service_items           - Service items (list, view)
#   /api/v2/catalog/item            - Catalog item fields
#   /api/v2/service_requests        - Service requests (create, update)
#   /api/v2/service_catalog/items   - Search service items, place request
#   /api/v2/service-catalog/items   - Create service catalog item
#   /api/v2/service-catalog/shared-fields — Shared fields (public v2 create/update/destroy/…)
#
# Private API Base Path:
#   /api/_/catalog                  - Service categories, items, requests, availability
#
# Endpoint categories covered:
#
#   ── Public API (v2) ──
#   Service Items         - list, view
#   Catalog Item Fields   - list all fields of a service item
#   Service Requests      - create, update
#   Search                - search service items
#   Place Request         - create a service request for a catalog item
#   Create Item           - create a new service catalog item
#
#   ── Private API ──
#   Service Categories    - create, list all service categories
#   Service Items         - list, view (with custom fields)
#   Additional Items      - list additional items of a bundle item
#   Availability          - check loaner item availability
#   Place Request         - create a service request (private)
#   Applicable Workspaces - list clients/workspaces for a service item
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Service Catalog API', type: :request do
#     include Integration::Core::ServiceCatalogApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists service items' do
#       list_service_items(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module Core
    module ServiceCatalogApiHelper
      include Integration::BaseApiHelper

      SERVICE_ITEMS_V2_PATH    = '/api/v2/service_items'
      CATALOG_V2_PATH          = '/api/v2/catalog'
      SERVICE_REQUESTS_V2_PATH = '/api/v2/service_requests'
      SERVICE_CATALOG_V2_PATH  = '/api/v2/service_catalog'
      SERVICE_CATALOG_V2_ITEMS = '/api/v2/service-catalog/items'
      SERVICE_CATALOG_SHARED_FIELDS_V2_PATH = '/api/v2/service-catalog/shared-fields'
      CATALOG_PATH             = '/api/_/catalog'

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — SERVICE ITEMS
      # ════════════════════════════════════════════════════════════════

      # List all service items.
      #
      # @param page [Integer, nil] Page number (default: 1)
      # @param per_page [Integer, nil] Results per page (default: 10)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_service_items(page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get SERVICE_ITEMS_V2_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # Retrieve a single service item by ID.
      #
      # @param service_item_id [Integer] ID of the service item
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_service_item(service_item_id:, headers: {})
        get "#{SERVICE_ITEMS_V2_PATH}/#{service_item_id}", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — SERVICE CATALOG SHARED FIELDS
      # ════════════════════════════════════════════════════════════════

      # POST JSON to public v2 shared-fields create (+workspace_id+ query scopes the workspace).
      #
      # @param workspace_id [Integer] Workspace display id
      # @param headers [Hash] Auth and content headers
      # @param root_json [Hash] Full JSON object to serialize (e.g. +{ shared_field: { ... } }+)
      # @return [Hash, Array, nil] Parsed JSON body
      def post_public_service_catalog_shared_fields_v2(workspace_id:, headers:, root_json:)
        uri = "#{SERVICE_CATALOG_SHARED_FIELDS_V2_PATH}?workspace_id=#{workspace_id}"
        post uri,
             params: root_json.to_json,
             headers: { 'Content-Type' => 'application/json', 'Accept' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # DELETE a shared field via public v2 API (+workspace_id+ query scopes the workspace).
      #
      # @param workspace_id [Integer] Workspace display id
      # @param shared_field_id [String, Integer] Shared field id
      # @param headers [Hash] Auth and accept headers
      # @return [Hash, Array, nil] Parsed JSON body (+nil+ for 204 No Content)
      def delete_public_service_catalog_shared_field_v2(workspace_id:, shared_field_id:, headers: {})
        uri = "#{SERVICE_CATALOG_SHARED_FIELDS_V2_PATH}/#{shared_field_id}?workspace_id=#{workspace_id}"
        delete uri,
               headers: { 'Accept' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # PUT JSON to public v2 shared-fields update (+workspace_id+ query scopes the workspace).
      #
      # @param workspace_id [Integer] Workspace display id
      # @param shared_field_id [String, Integer] Shared field id
      # @param headers [Hash] Auth and content headers
      # @param root_json [Hash] Full JSON object to serialize (e.g. +{ shared_field: { label: '...' } }+)
      # @return [Hash, Array, nil] Parsed JSON body
      def put_public_service_catalog_shared_field_v2(workspace_id:, shared_field_id:, headers:, root_json:)
        uri = "#{SERVICE_CATALOG_SHARED_FIELDS_V2_PATH}/#{shared_field_id}?workspace_id=#{workspace_id}"
        put uri,
            params: root_json.to_json,
            headers: { 'Content-Type' => 'application/json', 'Accept' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # GET a single shared field via public v2 API (+workspace_id+ query scopes the workspace).
      #
      # @param workspace_id [Integer] Workspace display id
      # @param shared_field_id [String, Integer] Shared field id
      # @param headers [Hash] Auth headers
      # @return [Hash, nil] Parsed JSON body (+shared_field+ root)
      def get_public_service_catalog_shared_field_v2(workspace_id:, shared_field_id:, headers: {})
        uri = "#{SERVICE_CATALOG_SHARED_FIELDS_V2_PATH}/#{shared_field_id}?workspace_id=#{workspace_id}"
        get uri, headers: { 'Accept' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Ensures the workspace has a persisted +service_catalog_reference_form+ (sync create for request specs;
      # production seeds this via +ServiceCatalogReferenceFormSeed+ async).
      #
      # Prefer this over {clear_available_service_catalog_shared_fields} when examples link shared fields to
      # catalog items: hard-deleting linked fields in +before+ can block on FormServ/central.
      #
      # @param workspace [Workspace, nil]
      # @return [void]
      def ensure_service_catalog_reference_form!(workspace)
        return if workspace.blank?

        workspace.reload
        return if workspace.service_catalog_reference_form.present?

        workspace.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true)
        workspace.service_catalog_reference_form.save!
      end

      # Deletes every field on the workspace +service_catalog_reference_form+ so specs avoid
      # +limit_reached+ when creating service catalog shared fields (leftovers from other examples or files).
      #
      # @param workspace [Workspace, nil]
      # @return [void]
      def clear_available_service_catalog_shared_fields(workspace)
        return if workspace.blank?

        ensure_service_catalog_reference_form!(workspace)

        reference_form = workspace.service_catalog_reference_form
        return if reference_form.blank?

        workspace_display_id = workspace.display_id
        reference_form_id = reference_form.id

        reference_form.fields.each do |field|
          reference_form.delete_field(field.id)
        rescue StandardError => e
          raise StandardError,
                "clear_available_service_catalog_shared_fields: delete_field(#{field.id}) failed " \
                "(workspace_display_id=#{workspace_display_id}, reference_form_id=#{reference_form_id}): #{e.message}",
                e.backtrace
        end
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CATALOG ITEM FIELDS
      # ════════════════════════════════════════════════════════════════

      # List all fields of a service item.
      #
      # @param service_item_id [Integer] ID of the service item
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_catalog_item_fields(service_item_id:, headers: {})
        get "#{CATALOG_V2_PATH}/item/#{service_item_id}/fields", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — SERVICE REQUESTS
      # ════════════════════════════════════════════════════════════════

      # Create a service request.
      #
      # @param body [Hash] Service request attributes (see service_request schema)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def create_service_request(body:, headers: {})
        post SERVICE_REQUESTS_V2_PATH, params: body.to_json, headers: headers
        parse_response_body
      end

      # Update a service request.
      #
      # @param service_request_id [Integer] ID of the service request to update
      # @param body [Hash] Updated attributes (see service_request_update schema)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_service_request(service_request_id:, body:, headers: {})
        put "#{SERVICE_REQUESTS_V2_PATH}/#{service_request_id}",
            params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — SEARCH SERVICE ITEMS
      # ════════════════════════════════════════════════════════════════

      # Search service items from the service catalog.
      #
      # @param search_term [String] Keywords to search for
      # @param user_email [String, nil] Search on behalf of a different user
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def search_service_catalog_items(search_term:, user_email: nil, page: nil,
                                       per_page: nil, headers: {})
        query_params = compact_params(
          search_term: search_term, user_email: user_email, page: page, per_page: per_page
        )
        get "#{SERVICE_CATALOG_V2_PATH}/items/search", params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — PLACE REQUEST
      # ════════════════════════════════════════════════════════════════

      # Place a service request for a catalog item (v2).
      #
      # @param display_id [Integer] Display ID of the service catalog item
      # @param body [Hash] Place request payload (see place_request schema)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def place_service_request_v2(display_id:, body:, headers: {})
        post "#{SERVICE_CATALOG_V2_PATH}/items/#{display_id}/place_request",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CREATE SERVICE CATALOG ITEM
      # ════════════════════════════════════════════════════════════════

      # Create a new service catalog item.
      #
      # @param body [Hash] Service catalog item attributes (service_item, workspace_id)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def create_service_catalog_item(body:, headers: {})
        post SERVICE_CATALOG_V2_ITEMS, params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API — CREATE SERVICE CATALOG ITEM
      # ════════════════════════════════════════════════════════════════

      # Create a service catalog item via the private admin endpoint (POST /catalog/items).
      #
      # The private endpoint returns an HTML redirect (not JSON), so this method
      # fetches the created item via +list_service_items_private+ and returns a
      # normalised hash: { 'service_item' => { 'name' => …, 'display_id' => …, 'id' => … } }.
      #
      # @param name [String] Item name
      # @param category_id [Integer] Category ID to place the item in
      # @param headers [Hash] HTTP headers (must include authentication cookie)
      # @return [Hash] Normalised service item hash
      def create_catalog_item_via_private_api(name:, category_id:, headers: {})
        cookie = headers['HTTP_COOKIE']
        post '/catalog/items', params: {
          catalog_item: {
            name: name,
            category_id: category_id,
            short_description: "Test item - #{name}",
            description: 'Integration test catalog item',
            visibility: 2
          },
          jsonData: [].to_json
        }, headers: { 'HTTP_COOKIE' => cookie, 'Content-Type' => 'application/x-www-form-urlencoded' }
        json = list_service_items_private(search_term: name, headers: headers)
        item = json['service_items'].find { |i| i['name'] == name }
        { 'service_item' => item }
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — UPDATE SERVICE CATALOG ITEM
      # ════════════════════════════════════════════════════════════════

      # Update a service catalog item by display ID.
      #
      # Sends PUT to /api/v2/service-catalog/items/:display_id with the
      # service_item payload and optional workspace_id.
      #
      # @param display_id [Integer] Display ID of the service catalog item
      # @param body [Hash] Service item attributes to update
      # @param workspace_id [Integer, nil] Workspace display ID (top-level param)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_service_catalog_item(display_id:, body:, workspace_id: nil, headers: {})
        params = { service_item: body }
        params[:workspace_id] = workspace_id if workspace_id
        put "#{SERVICE_CATALOG_V2_ITEMS}/#{display_id}",
            params: params, as: :json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — DELETE SERVICE CATALOG ITEM
      # ════════════════════════════════════════════════════════════════

      # Delete a service catalog item by display ID.
      #
      # Sends DELETE to /api/v2/service-catalog/items/:display_id.
      # On success the controller returns 204 No Content with an empty body,
      # so this method returns nil (parse_response_body on an empty body).
      #
      # @param display_id [Integer] Display ID of the service catalog item
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (nil on 204)
      def delete_service_catalog_item(display_id:, headers: {})
        delete "#{SERVICE_CATALOG_V2_ITEMS}/#{display_id}", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE — SERVICE CATEGORIES (CREATE)
      # ════════════════════════════════════════════════════════════════

      CATEGORIES_PRIVATE_PATH = '/catalog/categories.json'

      # Create a new service category via the private endpoint.
      #
      # Uses the workspace-scoped route (`/ws/:ws_id/catalog/categories.json`)
      # when +ws_id+ is provided, otherwise the default route.
      #
      # The private endpoint returns the category object directly (not wrapped
      # in a +service_category+ key). This method normalises the response to
      # +{ "service_category" => { … } }+ so callers can consistently use
      # +result.dig('service_category', 'id')+.
      #
      # @param name [String] Category name (defaults to a random name)
      # @param description [String, nil] Category description
      # @param ws_id [Integer, nil] Workspace display ID for workspace-scoped route
      # @param workspace_id [Integer, nil] Workspace ID passed in the request body
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body wrapped as { "service_category" => { … } }
      def create_service_category(name: "Category #{SecureRandom.hex(4)}", description: 'Test category', ws_id: nil, workspace_id: nil, headers: {})
        path = ws_id ? "/ws/#{ws_id}/catalog/categories.json" : CATEGORIES_PRIVATE_PATH
        body = { catalog_category: compact_params(name: name, description: description, workspace_id: workspace_id) }
        post path, params: body.to_json, headers: headers
        result = parse_response_body
        return result if result.nil? || result.key?('service_category')

        { 'service_category' => result }
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — SERVICE CATEGORIES (LIST)
      # ════════════════════════════════════════════════════════════════

      # List all service categories.
      #
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page
      # @param filter [String, nil] Filter condition
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_service_categories(page: nil, per_page: nil, filter: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page, filter: filter)
        get "#{CATALOG_PATH}/service-categories", params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — SERVICE ITEMS
      # ════════════════════════════════════════════════════════════════

      # List all service items via private API.
      #
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page
      # @param filter [String, nil] Filter condition
      # @param category_id [Integer, nil] Filter by service category ID
      # @param search_term [String, nil] Search query term
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_service_items_private(page: nil, per_page: nil, filter: nil,
                                     category_id: nil, search_term: nil, headers: {})
        query_params = compact_params(
          page: page, per_page: per_page, filter: filter,
          category_id: category_id, search_term: search_term
        )
        get "#{CATALOG_PATH}/service-items", params: query_params, headers: headers
        parse_response_body
      end

      # Retrieve a single service item via private API (includes custom fields).
      #
      # @param id [Integer] ID of the service item
      # @param view [String, nil] View type (e.g., for preview)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_service_item_private(id:, view: nil, headers: {})
        query_params = compact_params(view: view)
        get "#{CATALOG_PATH}/service-items/#{id}", params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — ADDITIONAL ITEMS (BUNDLE)
      # ════════════════════════════════════════════════════════════════

      # List additional service items of a bundle item.
      #
      # @param id [Integer] ID of the bundle service item
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page
      # @param view [String, nil] View type (e.g., for preview)
      # @param search_term [String, nil] Search query term
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_additional_items(id:, page: nil, per_page: nil, view: nil,
                                search_term: nil, headers: {})
        query_params = compact_params(
          page: page, per_page: per_page, view: view, search_term: search_term
        )
        get "#{CATALOG_PATH}/service-items/#{id}/additional-items",
            params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — AVAILABILITY (LOANER ITEMS)
      # ════════════════════════════════════════════════════════════════

      # Check availability of a loaner service item with available slots.
      #
      # @param id [Integer] ID of the service item
      # @param from_date [String] Availability start time (ISO 8601)
      # @param to_date [String] Availability end time (ISO 8601)
      # @param location_id [Integer, nil] Location ID filter
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (availability, temp_asset_id, slots)
      def check_service_item_availability(id:, from_date:, to_date:, location_id: nil, headers: {})
        query_params = compact_params(
          from_date: from_date, to_date: to_date, location_id: location_id
        )
        get "#{CATALOG_PATH}/service-items/#{id}/availability",
            params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — PLACE REQUEST
      # ════════════════════════════════════════════════════════════════

      # Place a service request for a catalog item via private API.
      #
      # @param item_id [Integer] ID of the service item
      # @param body [Hash] Place request payload (quantity, email, requested_for,
      #   parent_ticket_id, location_id, from_date, to_date, avail_asset,
      #   cc_emails, attachments, cloud_attachments, custom_fields, child_items)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def place_service_request_private(item_id:, body:, headers: {})
        post "#{CATALOG_PATH}/service-items/#{item_id}/place-request",
             params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — APPLICABLE WORKSPACES
      # ════════════════════════════════════════════════════════════════

      # List applicable workspaces (clients) for a service item.
      #
      # @param item_id [Integer] ID of the service item
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page
      # @param search [String, nil] Search filter for client names
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with clients array
      def list_service_item_workspaces(item_id:, page: nil, per_page: nil,
                                       search: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page, search: search)
        get "#{CATALOG_PATH}/service-items/#{item_id}/applicable-workspaces",
            params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — SHARED FIELDS (workspace-scoped)
      # ════════════════════════════════════════════════════════════════

      # Base path for shared fields in a workspace (private API).
      #
      # @param workspace_id [Integer] Workspace display id
      # @return [String] Absolute path under /api/_/ws/:id/...
      def workspace_shared_fields_base_path(workspace_id)
        "/api/_/ws/#{workspace_id}/service-catalog/shared-fields"
      end

      # List shared fields for a workspace (private API index).
      #
      # @param workspace_id [Integer] Workspace display id
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def list_workspace_shared_fields(workspace_id:, headers: {})
        get workspace_shared_fields_base_path(workspace_id), headers: headers
        parse_response_body
      end

      # Create a shared field on the workspace service catalog reference form.
      #
      # @param workspace_id [Integer] Workspace display id
      # @param shared_field [Hash] Attributes nested under +shared_field+ (field_type, label, field_options, choices, fields, …)
      # @param headers [Hash] HTTP headers (auth cookie and/or Authorization)
      # @param position [Integer, nil] Optional explicit position
      # @return [Hash, nil] Parsed JSON response body
      def create_workspace_shared_field(workspace_id:, shared_field:, headers: {}, position: nil)
        sf = shared_field.deep_dup
        sf[:position] = position if position
        body = { shared_field: sf }
        post workspace_shared_fields_base_path(workspace_id), params: body.to_json,
             headers: { 'Content-Type' => 'application/json', 'Accept' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Link a shared field to service items (async worker; use Sidekiq::Testing.inline! in specs).
      #
      # @param workspace_id [Integer] Workspace display id
      # @param shared_field_id [String, Integer] Shared field id
      # @param headers [Hash] HTTP headers
      # @param all_forms [Boolean] When true, link to every service item in the workspace
      # @param form_ids [Array<Integer>, nil] Catalog item internal ids to link
      # @return [Hash, nil] Parsed JSON body (often empty for 202)
      def link_workspace_shared_field(workspace_id:, shared_field_id:, headers:, all_forms: false,
                                      form_ids: nil)
        inner = {}
        inner[:all_forms] = true if all_forms
        inner[:form_ids] = form_ids if form_ids.present?
        post "#{workspace_shared_fields_base_path(workspace_id)}/#{shared_field_id}/link",
             params: { shared_field: inner }.to_json,
             headers: { 'Content-Type' => 'application/json', 'Accept' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Bulk-delete shared fields (private API).
      #
      # @param workspace_id [Integer] Workspace display id
      # @param ids [Array<String>, Array<Integer>] Shared field ids (string ids per API validation)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON response body
      def destroy_multiple_workspace_shared_fields(workspace_id:, ids:, headers: {})
        post "#{workspace_shared_fields_base_path(workspace_id)}/delete-multiple",
             params: { shared_field: { ids: ids.map(&:to_s) } }.to_json,
             headers: { 'Content-Type' => 'application/json', 'Accept' => 'application/json' }.merge(headers)
        parse_response_body
      end
    end
  end
end
