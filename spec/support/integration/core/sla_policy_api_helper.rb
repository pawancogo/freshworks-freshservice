# frozen_string_literal: true

require_relative '../base_api_helper'

# SLA Policy API Helper
#
# Provides helper methods for Change and Problem SLA policy private API operations
# used in request specs (type: :request). Controller: Sla::Api::SlaPoliciesController.
# Use parent_entity: :change or parent_entity: :problem to target the correct endpoint.
#
# API Base Paths:
#   /api/_/change_sla_policies  (parent_entity: :change)
#   /api/_/problem_sla_policies (parent_entity: :problem)
#
# Endpoints: index, create, show, update, destroy, reorder, filter_component_source_data
#
# Usage:
#   include Integration::Core::SlaPolicyApiHelper
#
#   list_sla_policies(parent_entity: :change, headers: auth_headers)
#   create_sla_policy(parent_entity: :problem, name: 'My SLA', headers: auth_headers)
#
module Integration
  module Core
    module SlaPolicyApiHelper
      include Integration::BaseApiHelper

      SLA_POLICIES_PATHS = {
        change: '/api/_/change_sla_policies',
        problem: '/api/_/problem_sla_policies'
      }.freeze

      # Minimal valid escalation per sla_policies_controller_spec (resolution level required; empty agents_id OK).
      DEFAULT_CHANGE_SLA_ESCALATIONS = {
        resolution: { '1' => { time: '900', agents_id: [] } }
      }.freeze

      # @param parent_entity [Symbol] :change or :problem
      # @return [String] Base path for the given entity
      def sla_policies_path(parent_entity)
        path = SLA_POLICIES_PATHS[parent_entity.to_sym]
        raise ArgumentError, "parent_entity must be :change or :problem, got: #{parent_entity.inspect}" unless path

        path
      end

      # Collection path for index / reorder / destroy when scoped to an ESM workspace.
      #
      # @param parent_entity [Symbol] :change or :problem
      # @param workspace_id [Integer, nil] Workspace display_id; nil uses account-level path
      # @return [String] API path
      def sla_policies_collection_path(parent_entity, workspace_id: nil)
        base = sla_policies_path(parent_entity)
        return base if workspace_id.nil?

        segment = base.split('/').last
        "/api/_/ws/#{workspace_id}/#{segment}"
      end

      # List SLA policies for the given parent entity.
      #
      # @param parent_entity [Symbol] :change or :problem
      # @param workspace_id [Integer, nil] When set, uses workspace-scoped collection path (ESM)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON (sla_policies array)
      def list_sla_policies(parent_entity:, workspace_id: nil, headers: {})
        get sla_policies_collection_path(parent_entity, workspace_id: workspace_id), headers: headers
        parse_response_body
      end

      # Create an SLA policy for the given parent entity.
      #
      # @param parent_entity [Symbol] :change or :problem
      # @param name [String] Policy name
      # @param description [String, nil] Description
      # @param active [Boolean, nil] Whether active
      # @param conditions [Hash, nil] Conditions (all: [...], any: [...])
      # @param escalations [Hash, nil] Escalation config (resolution: { "1" => { time, agents_id, ag_list }, ... })
      # @param sla_details_attributes [Array<Hash>, nil] SLA detail records
      # @param workspace_id [Integer, nil] Workspace display_id (ESM)
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON (sla_policy object)
      def create_sla_policy(parent_entity:, name:, description: nil, active: nil, conditions: nil,
                            escalations: nil, sla_details_attributes: nil, workspace_id: nil,
                            headers: {}, **extra)
        # PolicyValidation requires escalations.resolution; empty resolution {} fails validation.
        # workspace_id must NOT appear under sla_policy — Sla::PolicyConstants::SLA_ACCESSIBLE_FIELDS
        # excludes it; API returns invalid_field. Scope is the URL: /api/_/ws/:id/change_sla_policies (ESM).
        resolved_escalations = escalations.nil? ? DEFAULT_CHANGE_SLA_ESCALATIONS : escalations
        body = compact_params(
          name: name,
          description: description,
          active: active,
          conditions: conditions,
          escalations: resolved_escalations,
          sla_details_attributes: sla_details_attributes
        ).merge(extra.except(:workspace_id))
        post_path = workspace_id.nil? ? sla_policies_path(parent_entity) : sla_policies_collection_path(parent_entity, workspace_id: workspace_id)
        post post_path,
             params: { sla_policy: body },
             headers: headers,
             as: :json
        parse_response_body
      end

      # Get an SLA policy by id.
      #
      # @param parent_entity [Symbol] :change or :problem
      # @param id [Integer, String] SLA policy id
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON (sla_policy object)
      def get_sla_policy(parent_entity:, id:, workspace_id: nil, headers: {})
        get "#{sla_policies_collection_path(parent_entity, workspace_id: workspace_id)}/#{id}", headers: headers
        parse_response_body
      end

      # Update an SLA policy.
      #
      # @param parent_entity [Symbol] :change or :problem
      # @param id [Integer, String] SLA policy id
      # @param headers [Hash] HTTP headers
      # @param attrs [Hash] Attributes to update (name, description, active, conditions, escalations, sla_details_attributes)
      # @return [Hash, nil] Parsed JSON (sla_policy object)
      def update_sla_policy(parent_entity:, id:, workspace_id: nil, headers: {}, **attrs)
        put "#{sla_policies_collection_path(parent_entity, workspace_id: workspace_id)}/#{id}",
            params: { sla_policy: attrs },
            headers: headers,
            as: :json
        parse_response_body
      end

      # Delete (soft-delete) an SLA policy.
      #
      # @param parent_entity [Symbol] :change or :problem
      # @param id [Integer, String] SLA policy id
      # @param headers [Hash] HTTP headers
      # @return [nil] 204 No Content
      def delete_sla_policy(parent_entity:, id:, workspace_id: nil, headers: {})
        delete "#{sla_policies_collection_path(parent_entity, workspace_id: workspace_id)}/#{id}", headers: headers
        nil
      end

      # Reorder SLA policies.
      #
      # @param parent_entity [Symbol] :change or :problem
      # @param reorderlist [Hash] id => position map
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON
      def reorder_sla_policies(parent_entity:, reorderlist:, workspace_id: nil, headers: {})
        entity_str = parent_entity.to_s
        put "#{sla_policies_collection_path(parent_entity, workspace_id: workspace_id)}/reorder",
            params: { parent_entity: entity_str, reorderlist: reorderlist },
            headers: headers,
            as: :json
        parse_response_body
      end

      # Filter component source data (meta/fields for conditions).
      #
      # @param parent_entity [Symbol] :change or :problem
      # @param modules [Array<String>] Module names (e.g. ['change'], ['problem'])
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON
      def filter_sla_policy_component_source_data(parent_entity:, modules:, headers: {})
        get "#{sla_policies_path(parent_entity)}/filter_component_source_data",
            params: { modules: modules }, headers: headers
        parse_response_body
      end
    end
  end
end
