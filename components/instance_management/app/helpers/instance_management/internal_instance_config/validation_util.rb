# frozen_string_literal: true
module InstanceManagement
  module InternalInstanceConfig
    module ValidationUtil
      include InstanceManagement::InternalInstanceConfig::Constants
      # validate_instance_config_params method is used to validate the mandatory params required to populate/destroy instance configuration
      def validate_instance_config_params(config_params = params, is_clone = false, additional_meta = {})
        required_params = is_clone ? (INSTANCE_CONFIG_UNIQUE_ID_PARAMS - CLONE_EXCLUDED_UNIQUE_ID_PARAMS) : INSTANCE_CONFIG_UNIQUE_ID_PARAMS

        missing_keys = required_params - config_params.keys.map(&:to_s)
        raise_error_on_invalid_params(missing_keys)
        return if !is_clone && config_params[:request_action_type] == 'destroy'

        # Ensure all required fields for instance configuration are present
        params_to_validate = is_clone ? (INSTANCE_CONFIG_PARAMS - CLONE_EXCLUDED_CONFIG_PARAMS) : INSTANCE_CONFIG_PARAMS
        missing_keys = params_to_validate - config_params.keys.map(&:to_s)
        raise_error_on_invalid_params(missing_keys)

        # Ensure global workspace is not passed in params for non-global modules
        validate_global_workspace_in_req(config_params, additional_meta) if config_params['workspace_id'] == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def validate_ic_dependency_params(config_params = params, is_clone = false)
        required_params = is_clone ? (INSTANCE_CONFIG_DEPENDENCY_PARAMS - CLONE_EXCLUDED_DEPENDENCY_PARAMS) : INSTANCE_CONFIG_DEPENDENCY_PARAMS

        missing_dependency_keys = required_params - config_params.keys.map(&:to_s)
        raise_error_on_invalid_params(missing_dependency_keys)

        params_to_validate = is_clone ? (INSTANCE_CONFIG_DEPENDENCY_UNIQUE_PARAMS - CLONE_EXCLUDED_DEPENDENCY_UNIQUE_PARAMS) : INSTANCE_CONFIG_DEPENDENCY_UNIQUE_PARAMS
        missing_keys = params_to_validate - config_params[:primary_data].keys.map(&:to_s)
        raise_error_on_invalid_params(missing_keys)
      end

      # Helper to handle validation of instance configuration unique ID params
      def validate_unique_id_params(config)
        missing_keys = INSTANCE_CONFIG_UNIQUE_ID_PARAMS - config.keys
        raise_error_on_invalid_params(missing_keys) if missing_keys.present?
      end

      # validate_permission method is used to decide whether instance configuration can be populated or not.
      # If account is either 1. sandbox enabled and atleast sandbox account created once. 2. sandbox account, then only instance configuration will be populated.
      def validate_permission
        return if Account.current.can_populate_instance_configuration?(params[:model_namespace])

        render_json_with_err_log('Skipping to populate instance configuration as account is neither sandbox enabled nor sandbox!', 422)
      end

      def validate_flow_type
        return if params[:flow_type].blank? || FLOW_TYPES.include?(params[:flow_type])

        render_json_with_err_log("Invalid flow_type. Allowed values are: #{FLOW_TYPES.join(', ')}", 422)
      end

      def validate_clone_type
        return if CLONE_TYPES.value?(params[:clone_type])

        render_json_with_err_log("Invalid clone_type. Allowed values are: #{CLONE_TYPES.values.join(', ')}", 400)
      end

      # Helper for validating the bulk request structure
      def validate_bulk_request
        # Ensure the 'records' field is present and is an array
        return if params[:records].is_a?(Array) && params[:records].any?

        render_json_with_err_log('Bulk request should contain an array of records', 400)
      end

      private

      def clone_flow?(flow_type)
        flow_type == CLONE_FLOW
      end

      # Helper to raise an error for missing params
      def raise_error_on_invalid_params(missing_keys)
        raise "Missing required parameters: #{missing_keys.join(', ')}" if missing_keys.present?
      end

      def validate_global_workspace_in_req(config_params, additional_meta)
        model_config = config_params[:model_config] || additional_meta[:module_type]
        model_namespace = config_params[:model_namespace] || additional_meta[:entity_type]
        module_config = InstanceServiceModuleMapping.live_modules.find_by(module_config_name: model_config)
        return if module_config.present? && module_config.module_config_data['global']

        raise("Invalid workspace_id: Global workspace is not allowed for #{model_namespace}")
      end

      def render_json_with_err_log(message, status_code, err = nil)
        log_error_msg(err) if err.present?
        Rails.logger.error(message)
        render json: { error: message }, status: status_code
      end

      # log_error method is used to log the error message and backtrace in the rails logger.
      def log_error_msg(err)
        Rails.logger.error("#{err.message}\n#{err.backtrace.first(20).join("\n")}")
      end
    end
  end
end
