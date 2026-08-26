# frozen_string_literal: true

require_relative '../base_api_helper'

# Agent Group API Helper
#
# Provides helper methods for agent group API operations used in
# request specs (type: :request). Combines both the public v2 API for
# core CRUD and the private API for extended functionality.
#
# Public API Base Path:  /api/v2/groups
# Private API Base Path: /api/_/groups
#
# Endpoint categories covered:
#
#   ── Public API (v2) ──
#   Core CRUD          - create, list, get, update, delete agent groups
#
#   ── Private API (_) ──
#   Core CRUD          - create, list, get, update (PUT/PATCH), delete agent groups
#   All Groups         - list all agent groups (unpaginated)
#   Agents             - list agent IDs in a group
#   Agents with Detail - list agent details in a group
#   Autocomplete       - search agent groups by name
#   MS Teams           - notify restricted group leader on MS Team association
#   Restricted Group   - approval reminder, approval cancellation
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'Agent Group API', type: :request do
#     include Integration::UserManagement::AgentGroupApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists agent groups' do
#       list_agent_groups(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module UserManagement
    module AgentGroupApiHelper
      include Integration::BaseApiHelper

      AGENT_GROUPS_V2_PATH = '/api/v2/groups'
      AGENT_GROUPS_PATH    = '/api/_/groups'

      # ════════════════════════════════════════════════════════════════
      #  PUBLIC API (v2) — CORE CRUD
      # ════════════════════════════════════════════════════════════════

      # ────────────────────────────────────────────────────────────────
      #  AGENT GROUPS — CREATE (v2)
      # ────────────────────────────────────────────────────────────────

      # Create a new agent group via public API.
      #
      # @param name [String] Name of the group (required, 1-255 chars)
      # @param description [String, nil] Description about the group
      # @param escalate_to [Integer, nil] User ID for escalation
      # @param unassigned_for [String, nil] Escalation period (30m, 1h, 2h, 4h, 12h, 1d, 2d, 3d)
      # @param agent_ids [Array<Integer>, nil] User IDs of agents belonging to the group
      # @param members [Array<Integer>, nil] User IDs of group members
      # @param observers [Array<Integer>, nil] User IDs of group observers
      # @param leaders [Array<Integer>, nil] User IDs of group leaders
      # @param restricted [Boolean, nil] Whether the group is restricted
      # @param approval_required [Boolean, nil] Whether restricted group requires approval
      # @param auto_ticket_assign [Boolean, nil] Enable automatic ticket assignment
      # @param business_hours_id [Integer, nil] Business hours configuration ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters
      # @return [Hash, nil] Parsed JSON response body
      def create_agent_group_v2(name:, description: nil, escalate_to: nil,
                                unassigned_for: nil, agent_ids: nil, members: nil,
                                observers: nil, leaders: nil, restricted: nil,
                                approval_required: nil, auto_ticket_assign: nil,
                                business_hours_id: nil, headers: {}, **extra_params)
        params = compact_params(
          name: name, description: description, escalate_to: escalate_to,
          unassigned_for: unassigned_for, agent_ids: agent_ids, members: members,
          observers: observers, leaders: leaders, restricted: restricted,
          approval_required: approval_required, auto_ticket_assign: auto_ticket_assign,
          business_hours_id: business_hours_id
        ).merge(extra_params)

        post AGENT_GROUPS_V2_PATH, params: params.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  AGENT GROUPS — LIST (v2)
      # ────────────────────────────────────────────────────────────────

      # List all agent groups via public API with pagination.
      #
      # @param page [Integer, nil] Page number (default: 1)
      # @param per_page [Integer, nil] Results per page (default: 10)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_agent_groups_v2(page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get AGENT_GROUPS_V2_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  AGENT GROUPS — VIEW (v2)
      # ────────────────────────────────────────────────────────────────

      # Retrieve a single agent group by ID via public API.
      #
      # @param agent_group_id [Integer] ID of the agent group
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_agent_group_v2(agent_group_id:, headers: {})
        get "#{AGENT_GROUPS_V2_PATH}/#{agent_group_id}", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  AGENT GROUPS — UPDATE (v2)
      # ────────────────────────────────────────────────────────────────

      # Update an existing agent group via public API (PUT).
      #
      # @param agent_group_id [Integer] ID of the agent group to update
      # @param attrs [Hash] Agent group attributes to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_agent_group_v2(agent_group_id:, headers: {}, **attrs)
        put "#{AGENT_GROUPS_V2_PATH}/#{agent_group_id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  AGENT GROUPS — DELETE (v2)
      # ────────────────────────────────────────────────────────────────

      # Delete an agent group by ID via public API.
      #
      # @param agent_group_id [Integer] ID of the agent group to delete
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_agent_group_v2(agent_group_id:, headers: {})
        delete "#{AGENT_GROUPS_V2_PATH}/#{agent_group_id}", headers: headers
        nil
      end

      # List all agent groups via public API (unpaginated).
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with groups array
      def list_all_agent_groups_v2(headers: {})
        get "#{AGENT_GROUPS_V2_PATH}/all_groups", headers: headers
        parse_response_body
      end

      # List agents in a group via public API.
      #
      # @param agent_group_id [Integer] ID of the agent group
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, Array, nil] Parsed JSON response body (array of {id, name} or hash with agents key)
      def list_agent_group_agents_v2(agent_group_id:, headers: {})
        get "#{AGENT_GROUPS_V2_PATH}/#{agent_group_id}/agents", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — CORE CRUD
      # ════════════════════════════════════════════════════════════════

      # ────────────────────────────────────────────────────────────────
      #  AGENT GROUPS — CREATE (private)
      # ────────────────────────────────────────────────────────────────

      # Create a new agent group via private API.
      #
      # @param name [String] Name of the group (required, 1-255 chars)
      # @param description [String, nil] Description about the group
      # @param escalate_to [Integer, nil] User ID for escalation
      # @param unassigned_for [String, nil] Escalation period (30m, 1h, 2h, 4h, 12h, 1d, 2d, 3d)
      # @param agent_ids [Array<Integer>, nil] User IDs of agents belonging to the group
      # @param members [Array<Integer>, nil] User IDs of group members
      # @param observers [Array<Integer>, nil] User IDs of group observers
      # @param leaders [Array<Integer>, nil] User IDs of group leaders
      # @param restricted [Boolean, nil] Whether the group is restricted
      # @param approval_required [Boolean, nil] Whether restricted group requires approval
      # @param auto_ticket_assign [Boolean, nil] Enable automatic ticket assignment
      # @param business_hours_id [Integer, nil] Business hours configuration ID
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param extra_params [Hash] Additional parameters
      # @return [Hash, nil] Parsed JSON response body
      def create_agent_group(name:, description: nil, escalate_to: nil,
                             unassigned_for: nil, agent_ids: nil, members: nil,
                             observers: nil, leaders: nil, restricted: nil,
                             approval_required: nil, auto_ticket_assign: nil,
                             business_hours_id: nil, headers: {}, **extra_params)
        params = compact_params(
          name: name, description: description, escalate_to: escalate_to,
          unassigned_for: unassigned_for, agent_ids: agent_ids, members: members,
          observers: observers, leaders: leaders, restricted: restricted,
          approval_required: approval_required, auto_ticket_assign: auto_ticket_assign,
          business_hours_id: business_hours_id
        ).merge(extra_params)

        post AGENT_GROUPS_PATH, params: params.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  AGENT GROUPS — LIST (private)
      # ────────────────────────────────────────────────────────────────

      # List agent groups via private API with pagination.
      #
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_agent_groups(page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get AGENT_GROUPS_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  AGENT GROUPS — VIEW (private)
      # ────────────────────────────────────────────────────────────────

      # Retrieve a single agent group by ID via private API.
      #
      # @param id [Integer] ID of the agent group
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def get_agent_group(id:, headers: {})
        get "#{AGENT_GROUPS_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  AGENT GROUPS — UPDATE (private, full replacement)
      # ────────────────────────────────────────────────────────────────

      # Update an existing agent group via private API (PUT - full replacement).
      #
      # @param id [Integer] ID of the agent group to update
      # @param attrs [Hash] Agent group attributes to set
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def update_agent_group(id:, headers: {}, **attrs)
        put "#{AGENT_GROUPS_PATH}/#{id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  AGENT GROUPS — UPDATE (private, partial)
      # ────────────────────────────────────────────────────────────────

      # Partially update an existing agent group via private API (PATCH).
      #
      # @param id [Integer] ID of the agent group to update
      # @param attrs [Hash] Agent group attributes to update
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def patch_agent_group(id:, headers: {}, **attrs)
        patch "#{AGENT_GROUPS_PATH}/#{id}", params: attrs.to_json, headers: headers
        parse_response_body
      end

      # ────────────────────────────────────────────────────────────────
      #  AGENT GROUPS — DELETE (private)
      # ────────────────────────────────────────────────────────────────

      # Delete an agent group by ID via private API.
      #
      # @param id [Integer] ID of the agent group to delete
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def delete_agent_group(id:, headers: {})
        delete "#{AGENT_GROUPS_PATH}/#{id}", headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — ALL GROUPS
      # ════════════════════════════════════════════════════════════════

      # List all agent groups (unpaginated).
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def list_all_agent_groups(headers: {})
        get "#{AGENT_GROUPS_PATH}/all_groups", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — AGENTS IN GROUP
      # ════════════════════════════════════════════════════════════════

      # List agent IDs belonging to a group.
      #
      # @param id [Integer] ID of the agent group
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (array of {id, name})
      def list_agent_group_agents(id:, headers: {})
        get "#{AGENT_GROUPS_PATH}/#{id}/agents", headers: headers
        parse_response_body
      end

      # List agent details (id, name, email, avatar_url) for a group.
      #
      # @param id [Integer] ID of the agent group
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with agents array
      def list_agent_group_agents_with_details(id:, headers: {})
        get "#{AGENT_GROUPS_PATH}/#{id}/agents_with_details", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — SEARCH / AUTOCOMPLETE
      # ════════════════════════════════════════════════════════════════

      # Search agent groups via autocomplete.
      #
      # @param search [String] Search query string
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with groups array
      def search_agent_groups(search:, headers: {})
        get "#{AGENT_GROUPS_PATH}/autocomplete", params: { search: search }, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — MS TEAMS NOTIFICATION
      # ════════════════════════════════════════════════════════════════

      # Notify restricted group leader on MS Team association.
      #
      # @param id [Integer] ID of the agent group
      # @param team_name [String] Name of the MS Team
      # @param associated [Boolean] Whether the group is being associated or disassociated
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def notify_msteam_association(id:, team_name:, associated:, headers: {})
        params = { team_name: team_name, associated: associated }
        put "#{AGENT_GROUPS_PATH}/#{id}/notify_msteam_association",
            params: params.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — RESTRICTED GROUP APPROVALS
      # ════════════════════════════════════════════════════════════════

      # Send a restricted group approval reminder.
      #
      # @param id [Integer] ID of the agent group
      # @param approval_mapping_id [Integer] ID of the approval mapping
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body
      def restricted_group_approval_reminder(id:, approval_mapping_id:, headers: {})
        put "#{AGENT_GROUPS_PATH}/#{id}/restricted_group_approval_remainder",
            params: { approval_mapping_id: approval_mapping_id }.to_json, headers: headers
        parse_response_body
      end

      # Cancel a restricted group approval.
      #
      # @param id [Integer] ID of the agent group
      # @param approval_mapping_id [Integer] ID of the approval mapping to cancel
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil]
      def restricted_group_approval_cancel(id:, approval_mapping_id:, headers: {})
        put "#{AGENT_GROUPS_PATH}/#{id}/restricted_group_approval_cancel",
            params: { approval_mapping_id: approval_mapping_id }.to_json, headers: headers
        nil
      end

      # ════════════════════════════════════════════════════════════════
      #  CONVENIENCE / FACTORY METHODS
      # ════════════════════════════════════════════════════════════════

      # Build default agent group attributes suitable for creation.
      # Override any key by passing keyword arguments.
      #
      # @param overrides [Hash] Attribute overrides
      # @return [Hash] Agent group attributes hash
      def default_agent_group_attrs(**overrides)
        {
          name: "AgentGroup #{SecureRandom.hex(4)}",
          description: 'Auto-generated agent group for integration testing'
        }.merge(overrides)
      end

      # Create an agent group via private API and return its parsed data, raising on failure.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] Agent group attributes (defaults are provided)
      # @return [Hash] The created agent group hash from the response
      # @raise [RuntimeError] If the creation request does not return 201 or 202
      def create_agent_group!(headers:, **attrs)
        merged = default_agent_group_attrs(**attrs)
        create_agent_group(name: merged.delete(:name), headers: headers, **merged)
        parse_response_body!(expected_statuses: [201, 202], resource_name: 'agent group')&.dig('group')
      end
    end
  end
end
