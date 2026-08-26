# frozen_string_literal: true

# Config Set API Helper
#
# Provides HTTP helper methods for the Instance Management Config Set API
# endpoints. Covers create, index, show, selective sync, dependency
# calculation, and sync history.
#
# Routes:
#   v2 (public):   /api/v2/ws/:workspace_id/instance-management/config-sets
#   private:       /api/_/ws/:workspace_id/instance-management/config-sets
#
module Integration
  module InstanceManagement
    module ConfigSetApiHelper
      include Integration::BaseApiHelper

      V2_CONFIG_SETS_PATH = '/api/v2/ws/%<workspace_id>s/instance-management/config-sets'
      PRIVATE_CONFIG_SETS_PATH = '/api/_/ws/%<workspace_id>s/instance-management/config-sets'

      # Create a config set.
      #
      # @param workspace_id [Integer] workspace display_id used in the URL segment
      # @param body [Hash] request payload (nested under "config_set" automatically)
      # @param headers [Hash] request headers
      # @return [Hash, nil] parsed JSON response body
      def create_config_set(workspace_id:, body:, headers:)
        post(
          format(V2_CONFIG_SETS_PATH, workspace_id: workspace_id),
          params: { config_set: body }.to_json,
          headers: headers
        )
        parse_response_body
      end

      # Create a config set and raise on failure.
      #
      # @param (see #create_config_set)
      # @return [Hash] parsed JSON response body
      # @raise [RuntimeError] when the response is not 201
      def create_config_set!(workspace_id:, body:, headers:)
        json = create_config_set(workspace_id: workspace_id, body: body, headers: headers)
        raise "Failed to create config set: HTTP #{response.status} - #{response.body}" unless response.status == 201

        json
      end

      # List config sets for a workspace.
      #
      # @param workspace_id [Integer] workspace display_id
      # @param headers [Hash] request headers (Content-Type omitted for GET)
      # @param params [Hash] optional query params (operation_type, operation_context, etc.)
      # @return [Hash, nil] parsed JSON response body
      def list_config_sets(workspace_id:, headers:, params: {})
        get(
          format(V2_CONFIG_SETS_PATH, workspace_id: workspace_id),
          params: params,
          headers: headers.except('CONTENT_TYPE')
        )
        parse_response_body
      end

      # Calculate dependencies for a config set (private API only).
      #
      # @param workspace_id [Integer] workspace display_id
      # @param config_set_id [Integer] config set id
      # @param headers [Hash] request headers (must use cookie auth)
      # @return [Hash, nil] parsed JSON response body
      def calculate_dependencies(workspace_id:, config_set_id:, headers:)
        put(
          "#{format(PRIVATE_CONFIG_SETS_PATH, workspace_id: workspace_id)}/#{config_set_id}/calculate-dependencies",
          params: {}.to_json,
          headers: headers
        )
        parse_response_body
      end

      # Trigger selective sync for a config set.
      #
      # @param workspace_id [Integer] workspace display_id
      # @param config_set_id [Integer] config set id
      # @param headers [Hash] request headers
      def trigger_selective_sync(workspace_id:, config_set_id:, headers:)
        post(
          "#{format(V2_CONFIG_SETS_PATH, workspace_id: workspace_id)}/#{config_set_id}/selective-sync",
          params: {}.to_json,
          headers: headers
        )
      end

      # Get sync history for a workspace.
      #
      # @param workspace_id [Integer] workspace display_id
      # @param headers [Hash] request headers (Content-Type omitted for GET)
      # @return [Hash, nil] parsed JSON response body
      def get_sync_history(workspace_id:, headers:)
        get(
          "#{format(V2_CONFIG_SETS_PATH, workspace_id: workspace_id)}/sync-history",
          headers: headers.except('CONTENT_TYPE')
        )
        parse_response_body
      end
    end
  end
end
