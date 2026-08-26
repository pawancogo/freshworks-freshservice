# frozen_string_literal: true
module InstanceManagement
  class CalculateWsMissingDependencies < CalculateMissingDependencies
    include InstanceManagement::Core::Helpers::WsConfigFinderHelper

    def missing_dependencies(config_set, config_set_item_list, level)
      all_dependents = get_all_dependencies(config_set_item_list, config_set.source_account, config_set.source_workspace)
      Rails.logger.info("ALL dependents list - level - #{level} #{all_dependents.inspect}")
      return if all_dependents.blank?

      all_dependents.each_slice(BATCH_SIZE_FOR_DEPENDENCY_CALC) do |batch_dependents|
        required_dependents = batch_dependents.select { |dep| dep.required }
        available_dependents = get_available_configurations_in_target(batch_dependents, config_set)
        process_missing_dependents(config_set, {available_dependents: available_dependents, all_dependents: batch_dependents, level: level, required_dependents: required_dependents.uniq})
      end
    end

    def get_all_dependencies(items, account, workspace)
      return if items.blank?
      configurations = fetch_configurations(items, account, workspace).includes(dependent_configurations: :dependencies)
      configurations = configurations.flat_map(&:dependent_configurations)
      configurations.select! { |config| config.workspace_api_name.eql?(workspace.api_name) }
      configurations
    end
  end
end
