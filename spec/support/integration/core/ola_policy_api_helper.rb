# frozen_string_literal: true

require_relative '../base_api_helper'

# OLA Policy API Helper
#
# Provides helper methods for Operation Level Agreement (OLA) policy API
# operations used in request specs (type: :request). Uses the private API
# exclusively as there are no public v2 endpoints for OLA policies.
#
# Private API Base Path: /api/_/ola-policies
#
# Endpoint categories covered:
#
#   ── Private API (_) ──
#   Core CRUD    - create, list, get, update, delete OLA policies
#   Reorder      - reorder OLA policy positions
#   Meta-data    - get meta properties for OLA policy conditions
#   Fields       - list fields and choices for OLA policy conditions
#
# OLA Policy schema (key fields):
#   id, name, deleted, created_at, updated_at, is_default, parent_entity,
#   position, active, description, ola_targets, applicable_to, escalation
#
# parent_entity values: ticket, change, release, problem
#
# Usage:
#   Include this module in your request spec and call the helper methods
#   after setting up authentication via `generate_cookie(user)`.
#
#   RSpec.describe 'OLA Policy API', type: :request do
#     include Integration::Core::OlaPolicyApiHelper
#
#     let(:user) { User.find_by(email: 'sample@freshservice.com') }
#     let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(user) } }
#
#     it 'lists OLA policies' do
#       list_ola_policies(headers: auth_headers)
#       expect(response).to have_http_status(:ok)
#     end
#   end

module Integration
  module Core
    module OlaPolicyApiHelper
      include Integration::BaseApiHelper

      OLA_POLICIES_PATH = '/api/_/ola-policies'

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — LIST
      # ════════════════════════════════════════════════════════════════

      # List all OLA policies with minimal information.
      #
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Results per page
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with ola_policies array
      def list_ola_policies(page: nil, per_page: nil, headers: {})
        query_params = compact_params(page: page, per_page: per_page)
        get OLA_POLICIES_PATH, params: query_params, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — GET
      # ════════════════════════════════════════════════════════════════

      # Retrieve a single OLA policy by ID.
      #
      # @param id [Integer] ID of the OLA policy
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with ola_policy object
      def get_ola_policy(id:, headers: {})
        get "#{OLA_POLICIES_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — CREATE
      # ════════════════════════════════════════════════════════════════

      # Create an OLA policy.
      #
      # Required fields: name, parent_entity, ola_targets, applicable_to
      #
      # @param name [String] Policy name
      # @param parent_entity [String] Entity type (ticket, change, release, problem)
      # @param ola_targets [Array<Hash>] Array of OLA target objects with
      #   resolve_within (seconds, 900..31536000), business_hours (bool),
      #   escalation_enabled (bool), resolution_time_unit (1..4)
      # @param applicable_to [Hash] Matching conditions (any: [...] or all: [...])
      #   each condition: { name:, operator:, value:, evaluate_on: }
      # @param active [Boolean, nil] Whether the policy is active
      # @param description [String, nil] Policy description
      # @param escalation [Hash, nil] Escalation configuration with resolution
      #   levels (level, escalation_when, escalation_time, ag_list, agents_id)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with ola_policy object
      def create_ola_policy(name:, parent_entity:, ola_targets:, applicable_to:,
                            active: nil, description: nil, escalation: nil,
                            headers: {})
        body = {
          name: name,
          parent_entity: parent_entity,
          ola_targets: ola_targets,
          applicable_to: applicable_to,
          active: active,
          description: description,
          escalation: escalation
        }.compact

        post OLA_POLICIES_PATH, params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — UPDATE
      # ════════════════════════════════════════════════════════════════

      # Update an OLA policy.
      #
      # @param id [Integer] ID of the OLA policy
      # @param name [String, nil] Policy name
      # @param parent_entity [String, nil] Entity type
      # @param ola_targets [Array<Hash>, nil] OLA target objects
      # @param applicable_to [Hash, nil] Matching conditions
      # @param active [Boolean, nil] Whether the policy is active
      # @param description [String, nil] Policy description
      # @param escalation [Hash, nil] Escalation configuration
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with ola_policy object
      def update_ola_policy(id:, name: nil, parent_entity: nil, ola_targets: nil,
                            applicable_to: nil, active: nil, description: nil,
                            escalation: nil, headers: {})
        body = compact_params(
          name: name, parent_entity: parent_entity, ola_targets: ola_targets,
          applicable_to: applicable_to, active: active, description: description,
          escalation: escalation
        )

        put "#{OLA_POLICIES_PATH}/#{id}", params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — DELETE
      # ════════════════════════════════════════════════════════════════

      # Delete an OLA policy.
      #
      # @param id [Integer] ID of the OLA policy
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [nil] Returns nil (204 No Content on success)
      def delete_ola_policy(id:, headers: {})
        delete "#{OLA_POLICIES_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — REORDER
      # ════════════════════════════════════════════════════════════════

      # Reorder OLA policy positions.
      #
      # @param reorderlist [Hash] Key-value pairs of policy ID => new position
      #   e.g. { "1" => 2, "2" => 1 }
      # @param reordered_items [Array<Integer>] IDs of the policies being reordered
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body with ola_policies array
      def reorder_ola_policies(reorderlist:, reordered_items:, headers: {})
        body = { reorderlist: reorderlist, reordered_items: reordered_items }
        put "#{OLA_POLICIES_PATH}/reorder", params: body.to_json, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — META-DATA
      # ════════════════════════════════════════════════════════════════

      # Get meta properties for an OLA policy's condition data.
      #
      # @param id [Integer] ID of the OLA policy
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON response body (FilterComponentMetaModel)
      def get_ola_policy_metadata(id:, headers: {})
        get "#{OLA_POLICIES_PATH}/meta-data", params: { id: id }, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  PRIVATE API (_) — FIELDS
      # ════════════════════════════════════════════════════════════════

      # List fields and choices for OLA policy conditions.
      # Returns parent module and task module fields with possible choices.
      #
      # @param modules [Array<String>] Parent module names for tasks
      #   e.g. ['ticket'], ['change']
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Array, nil] Parsed JSON response body (OlaFieldResponseModel)
      def list_ola_policy_fields(modules:, headers: {})
        get "#{OLA_POLICIES_PATH}/fields", params: { modules: modules }, headers: headers
        parse_response_body
      end

      # ════════════════════════════════════════════════════════════════
      #  CONVENIENCE METHODS
      # ════════════════════════════════════════════════════════════════

      # Build default OLA policy attributes suitable for creation.
      # Override any key by passing keyword arguments.
      #
      # @param overrides [Hash] Attribute overrides
      # @return [Hash] OLA policy attributes hash
      def default_ola_policy_attrs(**overrides)
        {
          name: "OLA Policy #{SecureRandom.hex(4)}",
          parent_entity: 'ticket',
          description: 'Auto-generated OLA policy for integration testing',
          active: true,
          ola_targets: [
            {
              resolve_within: 3600,
              business_hours: false,
              escalation_enabled: false,
              resolution_time_unit: 2
            }
          ],
          applicable_to: {
            any: [
              {
                name: 'priority',
                operator: 'is',
                value: 1,
                evaluate_on: 'ticket'
              }
            ]
          }
        }.merge(overrides)
      end

      # Create an OLA policy and return its parsed data, raising on failure.
      #
      # @param headers [Hash] HTTP headers (must include authentication)
      # @param attrs [Hash] OLA policy attributes (defaults are provided)
      # @return [Hash] The created OLA policy hash from the response
      # @raise [RuntimeError] If the creation request does not return 201
      def create_ola_policy!(headers:, **attrs)
        merged = default_ola_policy_attrs(**attrs)
        create_ola_policy(
          name: merged.delete(:name),
          parent_entity: merged.delete(:parent_entity),
          ola_targets: merged.delete(:ola_targets),
          applicable_to: merged.delete(:applicable_to),
          headers: headers,
          **merged
        )
        parse_response_body!(expected_statuses: [201], resource_name: 'OLA policy')&.dig('ola_policy')
      end
    end
  end
end
