# frozen_string_literal: true

module Channel
  module Internal
    class LookupController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      include Va::WfAutomationDefinition

      skip_before_action :load_object
      before_action :validate_params, only: [:get_lookup_metadata]
      before_action :set_current_workspace

      # POST `/channel/internal/lookup/get_lookup_metadata`
      #
      # Get lookup metadata for the given lookup fields
      #
      # @Request body:
      #  {
      #     "name": "lf_bigint_04",
      #     "value": [
      #         "1575"
      #     ],
      #     "setter": "update_to_lf",
      #     "field_type": "custom_lookup",
      #  }
      # @Response:
      #  {
      #     "name": "lf_bigint_04",
      #     "value": [
      #         "1575"
      #     ],
      #     "setter": "update_to_lf",
      #     "field_type": "custom_lookup",
      #     "init_data": [
      #         {
      #             "id": 1575,
      #             "name": "agent one"
      #         }
      #     ]
      # }
      def get_lookup_metadata
        meta_data_lookup_fields_ws(current_workspace, filtered_json_data, module_type)
        @response_data = filtered_json_data
        render '/response'
      end

      def reader
        meta_values(filtered_json_data)
        @response_data = filtered_json_data
        render '/response'
      end

      private

      def current_workspace
        @current_workspace ||= Account.current.workspaces_from_cache_by_display_ids.fetch(params[:workspace_id].to_i,
          Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]).make_current
      end

      def module_type
        params[:module_type]
      end

      def filtered_json_data
        @filtered_json_data ||= JSON.parse(request.body.read).deep_symbolize_keys
      end

      def validate_params
        return if params.key?('module_type') && params['module_type'].present?

        unprocessable_entity_response
      end

      def unprocessable_entity_response
        @response_data = { error: true, message: 'Missing required parameter: module_type' }.to_json
        render '/response', status: :unprocessable_entity
      end
    end
  end
end
