# frozen_string_literal: true

require_relative 'base_api_helper'

# Workspace API Helper
#
# Provides helper methods for workspace private API operations
# used in request specs (type: :request). Wraps all CRUD, meta,
# data-migration, and notification endpoints for the Freshservice
# private workspace API.
#
# API Base Path: /api/_/workspaces
#
# Endpoints covered:
#   GET    /api/_/workspaces                                                - List Workspaces
#   POST   /api/_/workspaces                                                - Create Workspace
#   GET    /api/_/workspaces/:id                                            - View Workspace
#   PUT    /api/_/workspaces/:id                                            - Update Workspace (full)
#   PATCH  /api/_/workspaces/:id                                            - Update Workspace (partial)
#   GET    /api/_/workspaces/meta                                           - Template Data
#   POST   /api/_/workspaces/signup                                         - Signup Workspace
#   PUT    /api/_/workspaces/remove-section                                 - Remove Templates Section
#   POST   /api/_/workspaces/data-migration                                 - Migrate Data
#   GET    /api/_/workspaces/data-migration/status                          - Migration Status
#   POST   /api/_/workspaces/data-migration/:module/validate                - Validate Migration
#   GET    /api/_/workspaces/data-migration/:module                         - List Migration History
#   POST   /api/_/workspaces/data-migration/:module/filter-condition        - Save Filter Condition
#   GET    /api/_/workspaces/data-migration/:module/filter-condition        - Get Filter Conditions
#   PUT    /api/_/workspaces/:workspace_id/notification-preference          - Update Notification Preference
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Workspace API', type: :request do
#     include Integration::WorkspaceApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists workspaces' do
#       response_data = list_workspaces(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(response_data).to be_an(Array)
#     end
#   end

module Integration
  module WorkspaceApiHelper
    include Integration::BaseApiHelper

    WORKSPACES_PATH = '/api/_/workspaces'

    # ════════════════════════════════════════════════
    # CORE CRUD
    # ════════════════════════════════════════════════

    # ──────────────────────────────────────────────
    # LIST
    # ──────────────────────────────────────────────

    # List all workspaces (or clients in MSP mode).
    #
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Array<Hash>, nil] Parsed JSON response body (array of workspace/client objects)
    def list_workspaces(headers: {})
      get WORKSPACES_PATH, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # CREATE
    # ──────────────────────────────────────────────

    # Create a new workspace (or client in MSP mode).
    #
    # @param attrs [Hash] Workspace attributes (name, description, state, etc.)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def create_workspace(headers: {}, **attrs)
      params = { workspace: attrs }
      post WORKSPACES_PATH, params: params.to_json, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # VIEW
    # ──────────────────────────────────────────────

    # Retrieve a single workspace by ID.
    #
    # @param id [Integer] ID of the workspace to retrieve
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def get_workspace(id:, headers: {})
      get "#{WORKSPACES_PATH}/#{id}", headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # UPDATE (full replacement)
    # ──────────────────────────────────────────────

    # Update an existing workspace via PUT (full replacement).
    #
    # @param id [Integer] ID of the workspace to update
    # @param name [String] Name of the workspace
    # @param description [String] Description of the workspace
    # @param state [String] State of the workspace (active, draft, archived)
    # @param attrs [Hash] Additional workspace attributes
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def update_workspace(id:, headers: {}, **attrs)
      put "#{WORKSPACES_PATH}/#{id}", params: attrs.to_json, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # UPDATE (partial / patch)
    # ──────────────────────────────────────────────

    # Partially update an existing workspace via PATCH.
    #
    # @param id [Integer] ID of the workspace to update
    # @param attrs [Hash] Workspace attributes to update (name, description, state)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def patch_workspace(id:, headers: {}, **attrs)
      patch "#{WORKSPACES_PATH}/#{id}", params: attrs.to_json, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════
    # META / SETUP
    # ════════════════════════════════════════════════

    # ──────────────────────────────────────────────
    # TEMPLATE DATA (META)
    # ──────────────────────────────────────────────

    # Fetch template data for workspace ember pages.
    # Returns templates, unselected workspaces, and workspace interaction data.
    #
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def get_workspace_meta(headers: {})
      get "#{WORKSPACES_PATH}/meta", headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # SIGNUP
    # ──────────────────────────────────────────────

    # Perform workspace signup. Determines whether the account should be
    # in ESM mode or MSP mode during initial setup.
    #
    # @param msp [Boolean] True for MSP mode, false for ESM mode (required)
    # @param department [String] Department identifier (required, e.g., 'it')
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def signup_workspace(msp:, department:, headers: {})
      params = { msp: msp, department: department }
      post "#{WORKSPACES_PATH}/signup", params: params.to_json, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # REMOVE TEMPLATES SECTION
    # ──────────────────────────────────────────────

    # Remove the quick-add workspace section from the Manage Workspaces page.
    #
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body with workspace_interaction_data
    def remove_workspace_section(headers: {})
      put "#{WORKSPACES_PATH}/remove-section", params: {}.to_json, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════
    # DATA MIGRATION
    # ════════════════════════════════════════════════

    # ──────────────────────────────────────────────
    # MIGRATE
    # ──────────────────────────────────────────────

    # Trigger data migration from one workspace to another.
    #
    # @param source_workspace_id [Integer] Source workspace ID
    # @param target_workspace_id [Integer] Target workspace ID
    # @param mod [String] Module for migration (e.g., 'ticket', 'task')
    # @param count [Integer, nil] Count of items with filter conditions applied
    # @param triggered_at [String, nil] ISO 8601 datetime when count was triggered
    # @param filter [Array<Hash>, nil] Array of filter condition hashes
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [nil] Response body is empty on acceptance (202)
    def migrate_workspace_data(source_workspace_id:, target_workspace_id:, mod: 'ticket',
                               count: nil, triggered_at: nil, filter: nil, headers: {})
      params = compact_params(
        source_workspace_id: source_workspace_id,
        target_workspace_id: target_workspace_id,
        module: mod,
        count: count,
        triggered_at: triggered_at,
        filter: filter
      )
      post "#{WORKSPACES_PATH}/data-migration", params: params.to_json, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # MIGRATION STATUS
    # ──────────────────────────────────────────────

    # Get the current workspace data migration status.
    #
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body (status, progress_percentage, module)
    def get_migration_status(headers: {})
      get "#{WORKSPACES_PATH}/data-migration/status", headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # VALIDATE MIGRATION
    # ──────────────────────────────────────────────

    # Validate a workspace data migration request before executing it.
    #
    # @param mod [String] Module name (e.g., 'ticket', 'task')
    # @param source_workspace_id [Integer] Source workspace ID
    # @param target_workspace_id [Integer] Target workspace ID
    # @param triggered_at [String, nil] ISO 8601 datetime when action was triggered
    # @param filter [Array<Hash>, nil] Array of filter condition hashes
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body with validation results
    def validate_migration(mod:, source_workspace_id:, target_workspace_id:,
                           triggered_at: nil, filter: nil, headers: {})
      params = compact_params(
        source_workspace_id: source_workspace_id,
        target_workspace_id: target_workspace_id,
        triggered_at: triggered_at,
        filter: filter
      )
      post "#{WORKSPACES_PATH}/data-migration/#{mod}/validate", params: params.to_json, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # MIGRATION HISTORY
    # ──────────────────────────────────────────────

    # List all workspace migration history for a given module.
    #
    # @param mod [String] Module name (e.g., 'ticket', 'task')
    # @param page [Integer, nil] Page number for pagination
    # @param per_page [Integer, nil] Number of results per page
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, Array, nil] Parsed JSON response body
    def list_migration_history(mod:, page: nil, per_page: nil, headers: {})
      query_params = compact_params(page: page, per_page: per_page)
      get "#{WORKSPACES_PATH}/data-migration/#{mod}", params: query_params, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # SAVE FILTER CONDITION
    # ──────────────────────────────────────────────

    # Save filter conditions for a data migration module.
    #
    # @param mod [String] Module name ('ticket' or 'task')
    # @param source_workspace_id [Integer] Source workspace ID
    # @param target_workspace_id [Integer] Target workspace ID
    # @param conditions [Array<Hash>] Array of filter condition objects
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body
    def save_migration_filter_condition(mod:, source_workspace_id:, target_workspace_id:,
                                        conditions: [], headers: {})
      params = {
        source_workspace_id: source_workspace_id,
        target_workspace_id: target_workspace_id,
        module: mod,
        conditions: conditions
      }
      post "#{WORKSPACES_PATH}/data-migration/#{mod}/filter-condition", params: params.to_json, headers: headers
      parse_response_body
    end

    # ──────────────────────────────────────────────
    # GET FILTER CONDITIONS
    # ──────────────────────────────────────────────

    # Get filter conditions for a data migration module.
    #
    # @param mod [String] Module name ('ticket' or 'task')
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Array<Hash>, nil] Parsed JSON response body
    def get_migration_filter_conditions(mod:, headers: {})
      get "#{WORKSPACES_PATH}/data-migration/#{mod}/filter-condition", headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════
    # NOTIFICATION PREFERENCE
    # ════════════════════════════════════════════════

    # ──────────────────────────────────────────────
    # UPDATE NOTIFICATION PREFERENCE
    # ──────────────────────────────────────────────

    # Update workspace notification preference settings (MSP accounts).
    #
    # @param workspace_id [Integer] Workspace display ID
    # @param override [Boolean] Override flag for notification preference (required)
    # @param headers [Hash] HTTP headers (must include authentication)
    # @return [Hash, nil] Parsed JSON response body (e.g., { "success" => true })
    def update_notification_preference(workspace_id:, override:, headers: {})
      params = { override: override }
      put "#{WORKSPACES_PATH}/#{workspace_id}/notification-preference", params: params.to_json, headers: headers
      parse_response_body
    end

    # ════════════════════════════════════════════════
    # CONVENIENCE / FACTORY METHODS
    # ════════════════════════════════════════════════

    # Build default workspace attributes suitable for creation.
    # Override any key by passing keyword arguments.
    #
    # @param overrides [Hash] Attribute overrides
    # @return [Hash] Workspace attributes hash
    def default_workspace_attrs(**overrides)
      {
        name: "Workspace #{SecureRandom.hex(4)}",
        description: 'Auto-generated workspace for integration testing',
        state: 'active',
        template_type: 'it'
      }.merge(overrides)
    end

    # Create a workspace and return its parsed data, raising on failure.
    # Useful for setting up test prerequisites.
    #
    # @param headers [Hash] HTTP headers (must include authentication)
    # @param attrs [Hash] Workspace attributes (defaults are provided)
    # @return [Hash] The created workspace hash from the response
    # @raise [RuntimeError] If the creation request does not return 200
    def create_workspace!(headers:, **attrs)
      merged = default_workspace_attrs(**attrs)
      create_workspace(headers: headers, **merged)
      parse_response_body!(expected_statuses: [200, 201], resource_name: 'workspace')
    end
  end
end
