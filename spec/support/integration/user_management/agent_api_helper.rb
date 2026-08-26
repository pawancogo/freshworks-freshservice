# frozen_string_literal: true

require_relative '../base_api_helper'
require_relative '../workspace_api_helper'
require_relative 'agent_group_api_helper'

# Agent API Helper
#
# Provides helper methods for agent private API operations
# used in request specs (type: :request). Wraps all CRUD and
# ancillary endpoints for the Freshservice private agent API.
#
# API Base Path: /api/_/agents
#
# Endpoints covered:
#   POST   /api/_/agents                                      - Create Agent
#   GET    /api/_/agents                                      - List All Agents
#   GET    /api/_/agents/:user_id                             - View Agent
#   PUT    /api/_/agents/:user_id                             - Update Agent (full)
#   PATCH  /api/_/agents/:user_id                             - Update Agent (partial)
#   DELETE /api/_/agents/:user_id                             - Delete Agent (converts to requester)
#   DELETE /api/_/agents/:user_id/forget                      - Forget Agent (permanent deletion)
#   PUT    /api/_/agents/:user_id/reactivate                  - Reactivate Agent
#   PUT    /api/_/agents/:user_id/convert_to_requester        - Convert Agent to Requester
#   GET    /api/_/agents/me                                   - Get Current Agent
#   GET    /api/_/agents/:user_id/assumable_agents            - List Assumable Agents
#   GET    /api/_/agents/:agent_id/running-timer              - Get Agent's Running Timer
#   PUT    /api/_/agents/:id/toggle-holiday-theme             - Toggle Holiday Theme
#   PUT    /api/_/agents/:id/set-theme-preference             - Set Theme Preference
#   PUT    /api/_/agents/:id/entity-per-page                  - Set Entity Per Page
#   POST   /api/_/agents/create-bulk-agents-in-workspace      - Bulk Agent Addition
#   GET    /api/_/agent_fields                                - List All Agent Fields
#
#   ── Public API (v2) — workspace / groups / roles (agent show) ──
#   PUT    /api/v2/agents/:user_id/map_workspace_groups_and_roles  - Map workspace groups & roles
#   PUT    /api/v2/agents/:user_id/map_workspace                    - Map agent to workspace
#   PUT    /api/v2/agents/:user_id/unmap_workspace                 - Unmap agent from workspace
#   PUT    /api/v2/agents/:user_id/map_workspace_roles             - Map roles in workspace
#   PUT    /api/v2/agents/:user_id/map_workspace_groups            - Map member/observer groups in workspace
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Agent API', type: :request do
#     include Integration::UserManagement::AgentApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists agents' do
#       response_data = list_agents(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#       expect(response_data['agents']).to be_an(Array)
#     end
#   end

module Integration
  module UserManagement
    module AgentApiHelper
      include Integration::BaseApiHelper
      include Integration::WorkspaceApiHelper
      include Integration::UserManagement::AgentGroupApiHelper

      AGENTS_V2_PATH    = '/api/v2/agents'
      AGENTS_PATH       = '/api/_/agents'
      AGENT_FIELDS_PATH = '/api/_/agent_fields'

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2)
      #  Private show uses :private_api blueprint view which does NOT
      #  include PendingApprovalTransformer; v2 show uses :api_v2 which
      #  does. Use this when asserting pending-approval fields.
      #  Use {#create_agent_v2_with_body} for a flat merged POST body (+email+,
      #  +first_name+, +roles+, and other agent fields).
      # ════════════════════════════════════════════════════════════════

      # Retrieve a single agent by user ID via public API.
      #
      # @param user_id [Integer] User ID of the agent
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_agent_v2(user_id:, headers: {})
        get "#{AGENTS_V2_PATH}/#{user_id}", headers: headers
        parse_response_body
      end

      # Create an agent via the public API (v2).
      # Accepts arbitrary params (incl. role_ids)
      # and returns v2 error format with nested_field.
      #
      # @param params [Hash] Agent attributes (flexible — no required kwargs)
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def create_agent_v2(headers: {}, **params)
        post AGENTS_V2_PATH, params: params.to_json, headers: headers
        parse_response_body
      end

      # POST /api/v2/agents with a flat body: +email+, +first_name+, +roles+, and any other agent fields.
      def create_agent_v2_with_body(roles:, headers:, **fields)
        create_agent_v2(
          headers: headers,
          roles: roles,
          **fields
        )
      end

      # List agents via the public API (v2) with optional filters.
      #
      # @param filters [Hash] Query params (email, work_phone_number, page, per_page, etc.)
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def list_agents_v2(headers: {}, **filters)
        query_params = compact_params(**filters)
        get AGENTS_V2_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # Update an agent via the public API (v2).
      # Supports role_ids param which the private API does not permit for
      # assignment_scope changes.
      #
      # @param user_id [Integer] User ID of the agent to update
      # @param attrs [Hash] Agent attributes to set
      # @param headers [Hash] HTTP headers (must include Authorization)
      # @return [Hash, nil] Parsed JSON response body
      def update_agent_v2(user_id:, headers: {}, **attrs)
        put "#{AGENTS_V2_PATH}/#{user_id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # Deactivate an agent (convert to requester) via the public v2 API.
      #
      # @return [Hash, nil] Parsed JSON response body
      def delete_agent_v2(user_id:, headers: {})
        delete "#{AGENTS_V2_PATH}/#{user_id}", headers: headers
        parse_response_body
      end

      # Reactivate a deactivated agent via the public v2 API.
      #
      # @return [Hash, nil] Parsed JSON response body
      def reactivate_agent_v2(user_id:, headers: {})
        put "#{AGENTS_V2_PATH}/#{user_id}/reactivate", params: {}.to_json, headers: headers
        parse_response_body
      end

      # Map groups and roles for an agent within a workspace (combined endpoint).
      # Request body is wrapped into +api_agent+ by ParamsWrapper (same as external V2 client).
      #
      # @param user_id [Integer] Target agent's user id
      # @param headers [Hash] HTTP headers (auth + JSON content type as needed)
      # @param api_agent_attrs [Hash] Payload keys: :workspace_id, :member_of, :observer_of, :roles, etc.
      # @return [Hash, nil] Parsed JSON response body
      def map_workspace_groups_and_roles(user_id:, headers:, **api_agent_attrs)
        put "#{AGENTS_V2_PATH}/#{user_id}/map_workspace_groups_and_roles",
            params: api_agent_attrs.to_json,
            headers: headers
        parse_response_body
      end

      # Add a workspace privilege for the agent (+api_agent_attrs+ must include +:workspace_id+).
      #
      # @return [Hash, nil] Parsed JSON (agent payload) or nil on empty body
      def map_workspace(user_id:, headers:, **api_agent_attrs)
        put "#{AGENTS_V2_PATH}/#{user_id}/map_workspace",
            params: api_agent_attrs.to_json,
            headers: headers
        parse_response_body
      end

      # Remove workspace mapping. Returns 204 No Content with empty body on success.
      #
      # @return [Hash, nil] Parsed JSON if present; usually nil for 204
      def unmap_workspace(user_id:, headers:, **api_agent_attrs)
        put "#{AGENTS_V2_PATH}/#{user_id}/unmap_workspace",
            params: api_agent_attrs.to_json,
            headers: headers
        parse_response_body
      end

      # Assign roles for the agent in a workspace (+roles+ array, +:workspace_id+).
      #
      # @return [Hash, Array, nil] Parsed body (often an array of role rows) or error hash
      def map_workspace_roles(user_id:, headers:, **api_agent_attrs)
        put "#{AGENTS_V2_PATH}/#{user_id}/map_workspace_roles",
            params: api_agent_attrs.to_json,
            headers: headers
        parse_response_body
      end

      # Update member_of / observer_of for the agent in a workspace.
      #
      # @return [Hash, nil] Parsed JSON (+member_of+ / +observer_of+ keys) or errors
      def map_workspace_groups(user_id:, headers:, **api_agent_attrs)
        put "#{AGENTS_V2_PATH}/#{user_id}/map_workspace_groups",
            params: api_agent_attrs.to_json,
            headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CREATE
      # ──────────────────────────────────────────────

      # Create a new agent via the private API.
      #
      # @param email [String] Email address of the agent (required)
      # @param first_name [String] First name of the agent (required)
      # @param roles [Array<Hash>] Roles assigned to the agent (required).
      #   Each role hash: { role_id:, assignment_scope:, groups: [] }
      # @param last_name [String, nil] Last name of the agent
      # @param occasional [Boolean, nil] True for occasional agent, false for full-time
      # @param job_title [String, nil] Job title of the agent
      # @param work_phone_number [String, nil] Work phone number
      # @param mobile_phone_number [String, nil] Mobile phone number
      # @param department_ids [Array<Integer>, nil] IDs of departments associated with the agent
      # @param group_ids [Array<Integer>, nil] IDs of groups associated with the agent (deprecated)
      # @param member_of [Array<Integer>, nil] IDs of groups the agent is a member of
      # @param observer_of [Array<Integer>, nil] IDs of groups the agent is an observer of
      # @param location_id [Integer, nil] ID of the location associated with the agent
      # @param address [String, nil] Address of the agent
      # @param time_zone [String, nil] Time zone of the agent
      # @param language [String, nil] Language used by the agent (e.g., 'en')
      # @param background_information [String, nil] Description of the agent
      # @param scoreboard_level_id [Integer, nil] Arcade level (1-6)
      # @param signature [String, nil] Signature in HTML format
      # @param custom_fields [Hash, nil] Custom fields for the agent
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters to merge into the request body
      # @return [Hash, nil] Parsed JSON response body
      def create_agent(email:, first_name:, roles:, headers: {}, **extra_params)
        params = { email: email, first_name: first_name, roles: roles }
        params.merge!(extra_params)
        post AGENTS_PATH, params: params.to_json, headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # LIST
      # ──────────────────────────────────────────────

      # List all agents with optional filters and pagination.
      #
      # @param page [Integer, nil] Page number for pagination
      # @param per_page [Integer, nil] Number of results per page
      # @param email [String, nil] Filter agents by email address
      # @param mobile_phone_number [String, nil] Filter by mobile phone number
      # @param work_phone_number [String, nil] Filter by work phone number
      # @param state [String, nil] Filter by state: 'fulltime' or 'occasional'
      # @param active [Boolean, nil] Filter by active status (true/false)
      # @param query [String, nil] Compound query filter (URL encoded)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_agents(page: nil, per_page: nil, email: nil, mobile_phone_number: nil,
                      work_phone_number: nil, state: nil, active: nil, query: nil, headers: {})
        query_params = compact_params(
          page: page,
          per_page: per_page,
          email: email,
          mobile_phone_number: mobile_phone_number,
          work_phone_number: work_phone_number,
          state: state,
          active: active,
          query: query
        )

        get AGENTS_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # VIEW
      # ──────────────────────────────────────────────

      # Retrieve a single agent by user ID.
      #
      # @param user_id [Integer] User ID of the agent to retrieve
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_agent(user_id:, headers: {})
        get "#{AGENTS_PATH}/#{user_id}", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE (full replacement)
      # ──────────────────────────────────────────────

      # Update an existing agent via PUT (full replacement).
      #
      # @param user_id [Integer] User ID of the agent to update
      # @param attrs [Hash] Agent attributes to set
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_agent(user_id:, headers: {}, **attrs)
        put "#{AGENTS_PATH}/#{user_id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # UPDATE (partial / patch)
      # ──────────────────────────────────────────────

      # Partially update an existing agent via PATCH.
      #
      # @param user_id [Integer] User ID of the agent to update
      # @param attrs [Hash] Agent attributes to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def patch_agent(user_id:, headers: {}, **attrs)
        patch "#{AGENTS_PATH}/#{user_id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # DELETE (converts to requester)
      # ──────────────────────────────────────────────

      # Delete an agent by user ID via the private API. Converts the agent
      # to a requester.
      #
      # @param user_id [Integer] User ID of the agent to delete
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body containing the converted agent
      def delete_agent(user_id:, headers: {})
        delete "#{AGENTS_PATH}/#{user_id}", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # FORGET (permanent deletion)
      # ──────────────────────────────────────────────

      # Permanently delete an agent and all their tickets. This is irreversible.
      #
      # @param user_id [Integer] User ID of the agent to forget
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Response body is empty on successful deletion (204)
      def forget_agent(user_id:, headers: {})
        delete "#{AGENTS_PATH}/#{user_id}/forget", headers: headers
        nil
      end

      # ──────────────────────────────────────────────
      # REACTIVATE
      # ──────────────────────────────────────────────

      # Reactivate a deactivated agent.
      #
      # @param user_id [Integer] User ID of the agent to reactivate
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body containing the reactivated agent
      def reactivate_agent(user_id:, headers: {})
        put "#{AGENTS_PATH}/#{user_id}/reactivate", params: {}.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CREATE AND ACTIVATE
      # ──────────────────────────────────────────────

      # Create an agent and ensure it's activated.
      # reactivate_agent method is to activate a deactivate agent via API and not marking as active in the database
      # this method is to create an agent and mark it as active in the database
      # we have to use the DB call as the original flow would be mocking the email and then setting the password that need to be hardcoded
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Agent attributes passed to create_agent!
      # @return [Hash] The created agent data hash
      # @raise [RuntimeError] If agent creation or activation fails
      def create_and_activate_agent(headers:, **attrs)
        agent_data = create_agent!(headers: headers, **attrs)
        user_id = agent_data['id']

        # If API says "already activated" but user is still inactive, activate directly
        user = User.find(user_id)
        user.update_column(:active, true) unless user.active?

        agent_data
      end

      # Create an agent, activate it, and return the User object ready for auth.
      # reactivate_agent method is to activate a deactivate agent via API and not marking as active in the database
      # this method is to create an agent and mark it as active in the database andget single access token
      # we have to use the DB call as the original flow would be mocking the email and then setting the password that need to be hardcoded
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Agent attributes passed to create_agent!
      # @return [User] The activated User object with single_access_token set
      # @raise [RuntimeError] If agent creation or activation fails
      def create_and_activate_agent_user(headers:, **attrs)
        agent_data = create_agent!(headers: headers, **attrs)
        user_id = agent_data['id']

        # Activate and ensure token is set
        user = User.find(user_id)
        user.update_column(:active, true) unless user.active?
        user.reset_single_access_token! if user.single_access_token.blank?

        user
      end

      # ──────────────────────────────────────────────
      # CONVERT TO REQUESTER
      # ──────────────────────────────────────────────

      # Convert an agent to a requester.
      #
      # @param user_id [Integer] User ID of the agent to convert
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body containing the requester
      def convert_agent_to_requester(user_id:, headers: {})
        put "#{AGENTS_PATH}/#{user_id}/convert_to_requester", params: {}.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CURRENT AGENT (ME)
      # ──────────────────────────────────────────────

      # Retrieve the currently authenticated agent.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_current_agent(headers: {})
        get "#{AGENTS_PATH}/me", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # ASSUMABLE AGENTS
      # ──────────────────────────────────────────────

      # List user details of agents whom the given user can assume.
      #
      # @param user_id [Integer] ID of the user whose assumable agents to retrieve
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, Array, nil] Parsed JSON response body (array of { id, value, text })
      def list_assumable_agents(user_id:, headers: {})
        get "#{AGENTS_PATH}/#{user_id}/assumable_agents", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # RUNNING TIMER
      # ──────────────────────────────────────────────

      # Fetch the currently running timer for an agent.
      #
      # @param agent_id [Integer] ID of the agent whose running timer to retrieve
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with time_entry (or null)
      def get_agent_running_timer(agent_id:, headers: {})
        get "#{AGENTS_PATH}/#{agent_id}/running-timer", headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # TOGGLE HOLIDAY THEME
      # ──────────────────────────────────────────────

      # Toggle the holiday theme feature for an agent.
      #
      # @param user_id [Integer] User ID of the agent
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Response body is empty on success (204)
      def toggle_holiday_theme(user_id:, headers: {})
        put "#{AGENTS_PATH}/#{user_id}/toggle-holiday-theme", params: {}.to_json, headers: headers
        nil
      end

      # ──────────────────────────────────────────────
      # SET THEME PREFERENCE
      # ──────────────────────────────────────────────

      # Set the agent's theme preference.
      #
      # @param user_id [Integer] User ID of the agent
      # @param theme_preference [String] Theme preference (e.g., 'dark', 'light')
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Response body is empty on success (204)
      def set_theme_preference(user_id:, theme_preference:, headers: {})
        params = { theme_preference: theme_preference }
        put "#{AGENTS_PATH}/#{user_id}/set-theme-preference", params: params.to_json, headers: headers
        nil
      end

      # ──────────────────────────────────────────────
      # ENTITY PER PAGE
      # ──────────────────────────────────────────────

      # Set the entity per page count for an agent in TPCR modules.
      #
      # @param user_id [Integer] User ID of the agent
      # @param per_page_count [Integer] Number of entities per page (30, 50, 80, or 100)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Response body is empty on success (204)
      def set_entity_per_page(user_id:, per_page_count:, headers: {})
        params = { per_page_count: per_page_count }
        put "#{AGENTS_PATH}/#{user_id}/entity-per-page", params: params.to_json, headers: headers
        nil
      end

      # ──────────────────────────────────────────────
      # BULK AGENT CREATION
      # ──────────────────────────────────────────────

      # Create multiple agents in bulk within a workspace.
      #
      # @param agents [Array<Hash>] Array of agent hashes to create
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with failed_agents, success_agents, existing_agents
      def create_bulk_agents(agents:, headers: {})
        params = { agents: agents }
        post "#{AGENTS_PATH}/create-bulk-agents-in-workspace", params: params.to_json, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # AGENT FIELDS
      # ──────────────────────────────────────────────

      # List all agent fields (default and custom).
      #
      # @param page [Integer, nil] Page number for pagination
      # @param per_page [Integer, nil] Number of results per page
      # @param include_param [String, nil] Include related data (e.g., 'user_field_groups')
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with agent_fields array
      def list_agent_fields(page: nil, per_page: nil, include_param: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page, include: include_param)

        get AGENT_FIELDS_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # ──────────────────────────────────────────────
      # CONVENIENCE / FACTORY METHODS
      # ──────────────────────────────────────────────

      # Build default agent attributes suitable for creation.
      # Override any key by passing keyword arguments.
      #
      # @param overrides [Hash] Attribute overrides
      # @return [Hash] Agent attributes hash
      def default_agent_attrs(**overrides)
        {
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          first_name: "Agent#{SecureRandom.hex(3)}",
          roles: [{ role_id: 1, assignment_scope: 'entire_helpdesk' }]
        }.merge(overrides)
      end

      # Create an agent and return its parsed data, raising on failure.
      # Useful for setting up test prerequisites.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Agent attributes (defaults are provided)
      # @return [Hash] The created agent hash from the response
      # @raise [RuntimeError] If the creation request does not return 201/202
      def create_agent!(headers:, **attrs)
        merged = default_agent_attrs(**attrs)
        create_agent(
          email: merged.delete(:email),
          first_name: merged.delete(:first_name),
          roles: merged.delete(:roles),
          headers: headers,
          **merged
        )
        parse_response_body!(expected_statuses: [200, 201, 202], resource_name: 'agent')&.dig('agent')
      end

      # ════════════════════════════════════════════════════════════════
      #  ESM (MULTI-WORKSPACE) FIXTURES, STUBS & ASSERTIONS
      #  Uses {#create_workspace!} (WorkspaceApiHelper) and {#create_agent_group!}
      #  (AgentGroupApiHelper). +headers+ must allow workspace and group create.
      # ════════════════════════════════════════════════════════════════

      # Creates 2 IT workspaces via POST /api/_/workspaces and groups via POST /api/_/groups.
      # Returns { ws_ids, grp_ids, workspaceadmin_role_id, agent_role_id_it }.
      def esm_agent_api_setup_workspaces_and_groups(account, headers:)
        account.make_current
        ws_ids = esm_agent_api_create_two_it_workspaces(headers)
        # Request specs clear Account.current after HTTP calls; cache helpers use Account.current.id.
        account.make_current
        account.clear_workspaces_from_cache
        grp_ids = esm_agent_api_create_groups_for_workspaces(account, headers, ws_ids)
        esm_agent_api_workspace_setup_result(account, ws_ids, grp_ids)
      end

      def esm_agent_api_create_two_it_workspaces(headers)
        ws1 = create_workspace!(
          headers: headers,
          name: "esm_ws1_#{SecureRandom.hex(4)}",
          primary: false,
          template_type: 'it',
          state: 'active'
        )
        ws2 = create_workspace!(
          headers: headers,
          name: "esm_ws2_#{SecureRandom.hex(4)}",
          primary: false,
          template_type: 'it',
          state: 'active'
        )
        [
          esm_workspace_display_id_from_create_response(ws1),
          esm_workspace_display_id_from_create_response(ws2)
        ]
      end

      def esm_agent_api_create_groups_for_workspaces(account, headers, ws_ids)
        grp_ids = []
        2.times do
          ws_ids.each do |ws_display_id|
            account.make_current
            g = create_agent_group!(
              headers: headers,
              name: "grp_#{SecureRandom.hex(5)}",
              workspace_id: ws_display_id
            )
            grp_ids << g['id']
          end
        end
        grp_ids
      end

      def esm_agent_api_workspace_setup_result(account, ws_ids, grp_ids)
        {
          ws_ids: ws_ids,
          grp_ids: grp_ids,
          workspaceadmin_role_id: account.roles.find_or_create_by!(name: 'Workspace Admin').id,
          agent_role_id_it: account.roles.find_by!(name: 'IT Supervisor').id
        }
      end

      # @param body [Hash] Parsed JSON from POST /api/_/workspaces (WorkspaceBlueprint).
      def esm_workspace_display_id_from_create_response(body)
        id = body.is_a?(Hash) && (body['id'] || body.dig('workspace', 'id'))
        raise "expected workspace id in create response, got #{body.inspect}" if id.blank?

        id
      end

      # Unique email for ESM agent create payloads.
      def esm_unique_agent_email
        "esm_agent_#{SecureRandom.hex(6)}@gmail.com"
      end

      # Minimal agent fields for v2 create; merge +extra+ for workspace_ids, member_of, etc.
      def esm_agent_sample_params(email:, **extra)
        {
          email: email,
          first_name: "fn#{SecureRandom.hex(3)}",
          last_name: "ln#{SecureRandom.hex(3)}",
          job_title: 'Agent',
          time_zone: 'Chennai'
        }.merge(extra)
      end
    end
  end
end
