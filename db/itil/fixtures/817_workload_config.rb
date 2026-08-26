# frozen_string_literal: true

# Adding it here after seeding it_task_form and default_work_schedule
if Account.current.workload_management?
  wlm_config = ::Config.workload_management_config&.with_indifferent_access || {}
  workload_settings_hash = wlm_config.merge({ enabled: true })
  Account.current.configs.workload_management = workload_settings_hash.deep_symbolize_keys
end
