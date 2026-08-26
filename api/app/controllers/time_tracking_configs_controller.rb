# frozen_string_literal: true
# TimeTrackingConfigsController
#
# This controller manages time tracking configurations for different modules (ticket, problem, change, release).
# It provides endpoints to:
# 1. Get all configurations for all modules
# 2. Get configuration for a specific module including shared time_sheet_configs
# 3. Update configuration for a specific module
#
# Usage:
# GET /api/_/time-tracking-configs - Get all configurations
# GET /api/_/time-tracking-configs?module=ticket - Get ticket module configuration
# PUT /api/_/time-tracking-configs?module=ticket - Update ticket module configuration

class TimeTrackingConfigsController < ApiApplicationController
  include GlobalOnlyModuleValidationConcern
  include TimeTrackingConfigConstants

  skip_before_action :build_object, :load_object
  before_action_for_account :deny_time_tracking_config_access, mode: :itsm
  before_action :set_module_param, only: [:index, :update]
  before_action :validate_module_param, only: [:index, :update], if: -> { module_param_present? }
  before_action :validate_itil_module_access, only: [:index, :update], if: -> { module_param_present? && itil_module?(@module_param) }

  # GET /api/_/time-tracking-configs
  # Returns all time tracking configurations for all available modules
  #
  # GET /api/_/time-tracking-configs?module=<module_name>
  # Returns configuration for a specific module including shared time_sheet_configs
  # Parameters:
  #   module: one of 'ticket', 'problem', 'change', 'release'
  def index
    # If module parameter is provided, return module-specific configs
    if module_param_present?
      configs = current_configs
      module_config_key = "#{@module_param}_time_entry_configs".to_sym
      result = {
        time_sheet_configs: configs[:time_sheet_configs]
      }
      result[module_config_key] = configs[module_config_key]
    else
      # Return all configurations
      result = current_configs
    end
    render_data({ config: result })
  end

  # PUT /api/_/time-tracking-configs
  # Updates all time tracking configurations
  #
  # PUT /api/_/time-tracking-configs?module=<module_name>
  # Updates configuration for a specific module
  # Parameters:
  #   module: one of 'ticket', 'problem', 'change', 'release'
  #   config: hash containing configuration data
  def update
    render_custom_errors(validator, true) and return unless validator.valid?
    begin
      updated_config = module_param_present? ? update_module_config : update_all_configs
      render_data({ config: updated_config })
    rescue => e
      Rails.logger.error "Failed to update time tracking configs: #{e.message}"
      render_error_and_return(:failed_to_update_time_tracking_configs, 422)
    end
  end

  private

  def deny_time_tracking_config_access
    render_request_error(:require_feature, 403, feature: 'msp')
  end

  def set_module_param
    @module_param = params[:module]
  end

  def update_module_config
    module_config_key = "#{@module_param}_time_entry_configs".to_sym
    # Validate that the module config key exists in the request
    raise ArgumentError, "Missing configuration for module: #{@module_param}" unless request_params.key?(module_config_key)

    # Merge the module-specific configuration
    updated_configs = current_configs.deep_dup
    updated_configs[module_config_key] = updated_configs[module_config_key].deep_merge(request_params[module_config_key].deep_symbolize_keys)

    # Also update time_sheet_configs if provided
    updated_configs[:time_sheet_configs] = updated_configs[:time_sheet_configs].deep_merge(request_params[:time_sheet_configs].deep_symbolize_keys) if request_params.key?(:time_sheet_configs)

    Config.time_tracking = updated_configs
    updated_configs
  end

  def update_all_configs
    updated_configs = current_configs.deep_merge(request_params.deep_symbolize_keys)
    Config.time_tracking = updated_configs
    updated_configs
  end

  def current_configs
    db_configs = Config.time_tracking_config
    return {} unless db_configs

    # Filter out ITIL module configs if account doesn't have itil_modules feature
    db_configs = db_configs.slice(:time_sheet_configs, :ticket_time_entry_configs) unless current_account.features_included?(:itil_modules)

    db_configs
  end

  def validate_module_param
    render_error_and_return(:missing_type, 400) unless valid_module?(@module_param)
  end

  def validate_itil_module_access
    requires_feature(:itil_modules)
  end

  def valid_module?(module_param)
    VALID_MODULES.include?(module_param)
  end

  def itil_module?(module_param)
    %w[problem change release].include?(module_param)
  end

  def request_params
    params.require(:time_tracking_config).permit(PERMITTED_CONFIG_PARAMS)
  end

  def validate_filter_params
    params.permit(*ApiConstants::DEFAULT_PARAMS, *permitted_params)
  end

  def permitted_params
    %i(module config time_tracking_config)
  end

  def admin_module
    true
  end

  def module_param_present?
    @module_param_present ||= @module_param.present?
  end

  def validator
    @_validator ||= TimeTracking::ConfigValidation.new(params)
  end
end
