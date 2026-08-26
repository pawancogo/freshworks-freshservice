# frozen_string_literal: true

# Agent Role API Helper
#
# Provides helper methods for agent role API operations used in
# request specs (type: :request). Uses the private API exclusively
# as there are no public v2 endpoints for roles.
#
# Private API Base Path: /api/_/roles
#
# Endpoint categories covered:
#
#   ── Public API (v2) ──
#   View   - retrieve a single role by ID
#
#   ── Private API (_) ──
#   Create - create a custom role with specific privileges
#   Create - create a new custom role
#   Update - update an existing role
#   List   - list all roles (paginated)
#   View   - retrieve a single role by ID
#
# Role schema:
#   id, name, description, default, role_type, privileges, created_at, updated_at
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Agent Role API', type: :request do
#     include Integration::UserManagement::AgentRoleApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists roles' do
#       list_agent_roles(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module UserManagement
    module AgentRoleApiHelper
      include Integration::BaseApiHelper
      include Integration::UserManagement::AgentApiHelper

      AGENT_ROLES_V2_PATH = '/api/v2/roles'
      AGENT_ROLES_PATH = '/api/_/roles'

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — CREATE
      # ════════════════════════════════════════════════════════════════

      # Create a new agent role via the private API.
      #
      # The controller expects the payload root key `api_role` and maps
      # `privileges` to `privilege_list` internally (see CLEAN_PARAMS_MAPPING
      # in api/app/controllers/api_roles_controller.rb).
      #
      # @param name [String] Role name (required)
      # @param privileges [Array<String, Symbol>] Privilege names (e.g. [:view_ci, :manage_ci])
      # @param description [String, nil] Optional role description
      # @param role_type [Integer]   ROLE_TYPES = { admin_and_data: 0, admin: 1, data: 2 }.deep_freeze
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with role object
      def create_agent_role(name:, privileges:, description: nil, role_type: 2, headers: {})
        payload = {
          api_role: compact_params(
            name: name,
            privileges: Array(privileges).map(&:to_s),
            description: description,
            role_type: role_type
          )
        }

        post AGENT_ROLES_PATH, params: payload.to_json,
                               headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Create a role via the private API and raise on failure.
      #
      # @see #create_agent_role for parameter details
      # @return [Hash] The created role hash (under the 'role' key)
      # @raise [RuntimeError] If the response status is not 201
      def create_agent_role!(name:, privileges:, description: nil, role_type: 2, headers: {})
        create_agent_role(name: name, privileges: privileges, description: description,
                          role_type: role_type, headers: headers)
        parse_response_body!(expected_statuses: [201], resource_name: 'role')
      end

      #  PUBLIC API (v2) — VIEW
      # ════════════════════════════════════════════════════════════════

      # Retrieve a single role by ID via public API.
      #
      # @param id [Integer] ID of the role
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with role object
      def get_role_v2(id:, headers: {})
        get "#{AGENT_ROLES_V2_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # List all agent roles via public API with optional pagination.
      #
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with roles array
      def list_agent_roles_v2(page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get AGENT_ROLES_V2_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — CREATE
      # ════════════════════════════════════════════════════════════════

      # Create a new custom role.
      #
      # @param name [String] Role name
      # @param role_type [Integer] Role type
      # @param privileges [Array<String>] Privilege tokens
      # @param description [String, nil] Role description
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with role object
      def create_role(name:, role_type:, privileges:, description: nil, headers: {}, **extra_params)
        params = { api_role: { name: name, role_type: role_type, privileges: privileges } }
        params[:api_role][:description] = description if description
        params[:api_role].merge!(extra_params)

        post AGENT_ROLES_PATH, params: params.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — UPDATE
      # ════════════════════════════════════════════════════════════════

      # Update an existing role via private API.
      #
      # @param id [Integer] ID of the role to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Role attributes to update
      # @return [Hash, nil] Parsed JSON response body with role object
      def update_role(id:, headers: {}, **attrs)
        params = { api_role: attrs }
        put "#{AGENT_ROLES_PATH}/#{id}", params: params.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — LIST
      # ════════════════════════════════════════════════════════════════

      # List all agent roles with optional pagination.
      #
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with roles array
      def list_agent_roles(page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get AGENT_ROLES_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — VIEW
      # ════════════════════════════════════════════════════════════════

      # Retrieve a single agent role by ID.
      #
      # @param id [Integer] ID of the role
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with role object
      def get_agent_role(id:, headers: {})
        get "#{AGENT_ROLES_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # Create a role with specific privileges via RoleCreateService.
      # No role creation API exists; integration specs must use the service directly.
      # Requires Account.current to be set (call @account.make_current in spec before use).
      #
      # @param privilege_list [Array<String>] Privileges to assign
      # @param name [String, nil] Role name (default: random)
      # @return [Role] The created Role record
      def create_role_via_service(privilege_list:, name: nil)
        Account.current || raise('Account.current must be set before create_role_via_service (call @account.make_current)')
        role_params = {
          name: name || "Role_#{SecureRandom.hex(6)}",
          description: 'Integration test role',
          privilege_list: privilege_list,
          role_type: 0
        }
        RoleCreateService.new({ role_params: role_params, options: { perform_validation: false } }).call
      end

      # Create an agent with a restricted role (specific privileges) via the private API.
      # Requires Account.current to be set (call @account.make_current in spec before use).
      #
      # @param privilege_list [Array<String>] Privileges for the agent's role
      # @param cookie_headers [Hash] Headers with HTTP_COOKIE for private API auth
      # @return [Hash] The created agent hash from the response
      def create_restricted_agent(privilege_list:, cookie_headers:)
        role = create_role_via_service(privilege_list: privilege_list)
        create_agent!(
          headers: cookie_headers,
          roles: [{ role_id: role.id, assignment_scope: 'entire_helpdesk' }]
        )
      end
    end
  end
end
