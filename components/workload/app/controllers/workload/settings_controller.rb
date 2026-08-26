# frozen_string_literal: true

class Workload::SettingsController < Workload::ApplicationController
  skip_before_action :before_load_object, :load_object, :after_load_object
  skip_before_action :validate_workload_feature, only: %i[show update]
  before_action :check_wlm_flag, only: %i[show update]
  before_action :validate_wlm_settings, :set_delete_workflows_flag, only: :update

  def show
    @response_data = WorkloadBlueprint.render_as_hash(current_account.get_wlm_config, view: :settings)
    render '/response'
  end

  def update
    wlm_config = ::Config.workload_management_config&.with_indifferent_access
    workload_settings_hash = wlm_config.present? ? wlm_config.merge(update_params.to_h) : update_params.to_h
    current_account.configs.workload_management = workload_settings_hash.deep_symbolize_keys
    @response_data = WorkloadBlueprint.render_as_hash(current_account.get_wlm_config, view: :settings)
    render '/response'
  end

  private

  def check_wlm_flag
    head :not_found unless current_account.workload_management?
  end

  def update_params
    w_params = params.require(:setting).except(:workflow_mappings, :delete_default_workflows).permit(:enabled, allocation_levels: [low_workload: [:percentage, :inclusive], high_workload: [:percentage, :inclusive]])
    w_params[:workload_settings] = { allocation_levels: w_params.delete(:allocation_levels) } if w_params.key?(:allocation_levels)
    w_params
  end

  # will move this to separate validation file
  def validate_wlm_settings
    @allocation_levels = params['setting']['allocation_levels']
    valid_enabled_flag? && allocations_keys? && valid_allocation_levels_percentage? && valid_allocation_levels_inclusive? && valid_levels?
  end

  def valid_enabled_flag?
    return unless params[:setting][:enabled] && [true, false].exclude?(params[:setting][:enabled])
    render_errors({ message: I18n.t('workload-management.errors.enabled') }) and return false
  end

  # check has workload allocation keys
  def allocations_keys?
    return true if @allocation_levels.present? && @allocation_levels.key?('low_workload') && @allocation_levels.key?('high_workload')
    render_errors({ message: I18n.t('workload-management.errors.allocation_keys_required') }) and return false
  end

  # check workload percentages are in number
  def valid_allocation_levels_percentage?
    return true if (@allocation_levels['low_workload']['percentage'].is_a? Integer) && (@allocation_levels['high_workload']['percentage'].is_a? Integer)
    render_errors({ message: I18n.t('workload-management.errors.percentage') }) and return false
  end

  # check workload inclusive operator is boolean
  def valid_allocation_levels_inclusive?
    return true if !!@allocation_levels['low_workload']['inclusive'] == @allocation_levels['low_workload']['inclusive'] && !!@allocation_levels['high_workload']['inclusive'] == @allocation_levels['high_workload']['inclusive']
    render_errors({ message: I18n.t('workload-management.errors.inclusive') }) and return false
  end

  # check low workload percentage >= 0 and < high workload percentage
  def valid_levels?
    render_errors({message: I18n.t('workload-management.errors.invalid_allocation_level')}) and return false if @allocation_levels['low_workload']['percentage'] < 0 || @allocation_levels['high_workload']['percentage'] < 0
    if @allocation_levels['high_workload']['inclusive'] && @allocation_levels['low_workload']['inclusive']
      is_valid = @allocation_levels['low_workload']['percentage'] < @allocation_levels['high_workload']['percentage']
    else
      is_valid = @allocation_levels['low_workload']['percentage'] <= @allocation_levels['high_workload']['percentage']
    end
    return true if is_valid
    render_errors({message: I18n.t('workload-management.errors.invalid_level')}) and return false
  end

  def set_delete_workflows_flag
    RequestStore.store[:delete_wlm_workflows] = !params[:setting][:enabled] && params[:setting][:delete_default_workflows]
  end
end
