# frozen_string_literal: true

require_relative '../base_api_helper'

# Business Hour Policy API Helper
#
# Provides helper methods for Business Hour Policy (business calendar policy) private API
# operations used in request specs (type: :request).
# Controller: BusinessCalendarPoliciesController (api/app/controllers/business_calendar_policies_controller.rb).
#
# API Base Path: /api/_/ws/:workspace_id/business_hour_policies
#
# Endpoints: index, create, show, update, destroy, reorder, filter_component_source_data
#
# Usage:
#   include Integration::Core::BusinessHourPolicyApiHelper
#
#   list_business_hour_policies(workspace_id: 1, module_type: 'ticket', headers: auth_headers)
#   create_business_hour_policy(workspace_id: 1, module_type: 'ticket', name: 'Policy', headers: auth_headers)
#
module Integration
  module Core
    module BusinessHourPolicyApiHelper
      include Integration::BaseApiHelper

      # @param workspace_id [Integer, String] Workspace display_id
      # @return [String] Base path for business hour policies in the workspace
      def business_hour_policies_path(workspace_id)
        "/api/_/ws/#{workspace_id}/business_hour_policies"
      end

      # List business hour policies for the workspace.
      #
      # @param workspace_id [Integer, String] Workspace display_id
      # @param module_type [String, Symbol, nil] Filter by module: 'ticket', 'change', 'problem'
      # @param total_entries [Boolean, nil] Include total_entries in query
      # @param view [String, nil] e.g. 'global' for account-level index
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON (business_hour_policies or business_calendar_policies array)
      def list_business_hour_policies(workspace_id:, module_type: nil, total_entries: nil, view: nil, headers: {})
        params = compact_params(module_type: module_type, total_entries: total_entries, view: view)
        get business_hour_policies_path(workspace_id), params: params, headers: headers
        parse_response_body
      end

      # Create a business hour policy.
      #
      # @param workspace_id [Integer, String] Workspace display_id
      # @param module_type [String, Symbol] 'ticket', 'change', or 'problem'
      # @param name [String] Policy name
      # @param description [String, nil] Description
      # @param business_calendar_id [Integer, nil] Business calendar id
      # @param data [Hash, nil] Conditions (e.g. { conditions: { all: [...], any: [...] } })
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON (business_calendar_policy object)
      def create_business_hour_policy(workspace_id:, module_type:, name:, description: nil,
                                      business_calendar_id: nil, data: nil, headers: {})
        body = compact_params(
          module_type: module_type.to_s,
          name: name,
          description: description,
          business_calendar_id: business_calendar_id,
          data: data
        )
        post business_hour_policies_path(workspace_id),
             params: { business_calendar_policy: body }.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Get a business hour policy by id.
      #
      # @param workspace_id [Integer, String] Workspace display_id
      # @param id [Integer, String] Policy id
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON (business_calendar_policy object)
      def get_business_hour_policy(workspace_id:, id:, headers: {})
        get "#{business_hour_policies_path(workspace_id)}/#{id}", headers: headers
        parse_response_body
      end

      # Update a business hour policy.
      #
      # @param workspace_id [Integer, String] Workspace display_id
      # @param id [Integer, String] Policy id
      # @param headers [Hash] HTTP headers
      # @param attrs [Hash] Attributes to update (name, description, business_calendar_id, data)
      # @return [Hash, nil] Parsed JSON (business_calendar_policy object)
      def update_business_hour_policy(workspace_id:, id:, headers: {}, **attrs)
        put "#{business_hour_policies_path(workspace_id)}/#{id}",
            params: { business_calendar_policy: attrs }.to_json,
            headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Delete a business hour policy.
      #
      # @param workspace_id [Integer, String] Workspace display_id
      # @param id [Integer, String] Policy id
      # @param headers [Hash] HTTP headers
      # @return [nil] 204 No Content
      def delete_business_hour_policy(workspace_id:, id:, headers: {})
        delete "#{business_hour_policies_path(workspace_id)}/#{id}", headers: headers
        nil
      end

      # Reorder business hour policies.
      #
      # @param workspace_id [Integer, String] Workspace display_id
      # @param module_type [String, Symbol] 'ticket', 'change', or 'problem'
      # @param reorderlist [Hash] id => position map
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON
      def reorder_business_hour_policies(workspace_id:, module_type:, reorderlist:, headers: {})
        put "#{business_hour_policies_path(workspace_id)}/reorder",
            params: { module_type: module_type.to_s, reorderlist: reorderlist }.to_json,
            headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Filter component source data (meta/fields for condition builder).
      #
      # @param workspace_id [Integer, String] Workspace display_id
      # @param modules [Array<String>] Module names (e.g. ['ticket'], ['change'], ['problem'])
      # @param headers [Hash] HTTP headers
      # @return [Hash, nil] Parsed JSON
      def filter_business_hour_policy_component_source_data(workspace_id:, modules:, headers: {})
        get "#{business_hour_policies_path(workspace_id)}/filter_component_source_data",
            params: { modules: modules }, headers: headers
        parse_response_body
      end
    end
  end
end
