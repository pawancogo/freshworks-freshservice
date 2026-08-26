# frozen_string_literal: true

module WorkloadHelper
  def enable_workload_management
    Account.current.features.workload_management.create unless Account.current.has_features?([:workload_management])
    Account.current.reload
    wlm_config = ::Config.workload_management_config&.with_indifferent_access
    workload_settings_hash = wlm_config.present? ? wlm_config.merge({ 'enabled': true }) : { 'enabled': true }
    Account.current.configs.workload_management = workload_settings_hash.deep_symbolize_keys
  end

  def disable_workload_management
    wlm_config = ::Config.workload_management_config&.with_indifferent_access
    workload_settings_hash = wlm_config.present? ? wlm_config.merge({ 'enabled': false }) : { 'enabled': false }
    Account.current.configs.workload_management = workload_settings_hash.deep_symbolize_keys
  end
end
