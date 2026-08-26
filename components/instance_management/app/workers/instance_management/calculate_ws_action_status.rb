# frozen_string_literal: true

module InstanceManagement
  class CalculateWsActionStatus < CalculateActionStatus
    include InstanceManagement::Core::Helpers::WsConfigFinderHelper

    def compute_action_status(config_set)
      all_configurations = fetch_configurations(config_set.config_set_items, config_set.source_account, config_set.source_workspace)

      all_configurations.each_slice(BATCH_SIZE_FOR_DEPENDENCY_CALC) do |batch_configurations|
        available_configurations = get_available_configurations_in_target(batch_configurations, config_set)
        update_action_status(config_set, batch_configurations, available_configurations)
      end
    end

    def update_config_items(config_set, configurations, action_type)
      config_set_items = fetch_items_from_configurations(config_set, configurations, config_set.source_workspace)
      config_set_items.update_all(action_type: InstanceManagement::ConfigSetItem.action_types[action_type])
    end

    def fetch_items_from_configurations(config_set, configurations, workspace)
      query_values = query_to_search(configurations, workspace)

      config_set.config_set_items.where("(module_type, entity_api_name, workspace_api_name) IN (#{query_values})")
    end
  end
end
