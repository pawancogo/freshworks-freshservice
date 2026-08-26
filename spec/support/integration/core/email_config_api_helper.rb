# frozen_string_literal: true

require_relative '../base_api_helper'

# Email Config API Helper
#
# Provides helper methods for email config private API operations used in request specs
# (type: :request). Controller: ApiEmailConfigsController (api/app/controllers/api_email_configs_controller.rb).
#
# API Base Path: /api/_/email_configs
#
# Endpoints covered:
#   GET /api/_/email_configs - List email configs (index)
#
# Query params: workspace_id, workspace_ids (comma-separated), all_workspaces, query_hash (JSON array)
#
# Usage:
#   include Integration::Core::EmailConfigApiHelper
#
#   list_email_configs(headers: auth_headers)
#   list_email_configs(workspace_id: 1, headers: auth_headers)
#   list_email_configs(workspace_ids: '1,2', all_workspaces: true, headers: auth_headers)
#
module Integration
  module Core
    module EmailConfigApiHelper
      include Integration::BaseApiHelper

      EMAIL_CONFIGS_PATH = '/api/_/email_configs'

      # List email configs (index).
      #
      # @param workspace_id [Integer, String, nil] Filter by single workspace (display_id)
      # @param workspace_ids [String, nil] Comma-separated workspace ids for scoping
      # @param all_workspaces [Boolean, nil] If true, scope to all workspaces (excludes archived)
      # @param query_hash [Array, String, nil] Filter query (array of hashes); if String, will be passed as-is (caller may JSON.encode)
      # @param headers [Hash] HTTP headers (must include authentication)
      # @return [Hash, nil] Parsed JSON (email_configs array)
      def list_email_configs(workspace_id: nil, workspace_ids: nil, all_workspaces: nil, query_hash: nil, headers: {})
        params = compact_params(
          workspace_id: workspace_id,
          workspace_ids: workspace_ids,
          all_workspaces: all_workspaces,
          query_hash: query_hash.is_a?(String) ? query_hash : (query_hash && query_hash.to_json)
        )
        get EMAIL_CONFIGS_PATH, params: params, headers: headers
        parse_response_body
      end
    end
  end
end
