# frozen_string_literal: true

module InstanceManagementClient
  class ConfigurationDependency
    attr_reader :dependency, :configuration, :model_class, :modified_dependencies, :parent_configurations

    def initialize(args)
      @dependency = args[:dependency]
      @configuration = args[:configuration]
      @model_class = args[:model_class]
      @modified_dependencies = args[:modified_dependencies]
      @parent_configurations = args[:parent_configurations_ids]
    end

    def create
      dependent_configuration = Account.current.instance_configurations.find_or_initialize_by(
        entity_api_name: dependency[:api_name],
        workspace_api_name: dependency[:workspace_api_name],
        module_type: dependency[:module_type]
      )
      if dependent_configuration.new_record? && InstanceManagement::InstanceModulesConfiguration.only_referred_configurations.include?(dependent_configuration.module_type)
        dependent_configuration.assign_attributes(configuration_attributes)
        Rails.logger.info("IM_DEPENDENCY:: Configuration was not present while adding dependency - #{dependent_configuration.entity_type} - #{dependent_configuration.entity_api_name} - #{dependent_configuration.workspace_api_name} - parent_configurations: #{parent_configurations.inspect}")
        dependent_configuration.save!
        SidekiqWorker.enqueue(InstanceManagement::ComputeDependenciesWorker, { configuration_id: dependent_configuration.id, parent_configuration_ids: parent_configurations }) if parent_configurations.length <= 3 && Account.current.cloned_instance.completed?
      end
      modified_dependencies << dependent_configuration.id
      modified_dependencies
    end

    def configuration_attributes
      {
        entity_id: dependency[:entity_id],
        entity_type: dependency[:entity_type],
        title: dependency[:title],
        visible: dependency[:visible],
        parent_entity_api_name: dependency[:parent_entity_api_name],
        parent_ws_api_name: dependency[:parent_ws_api_name],
        parent_module_type: dependency[:parent_module_type]
      }
    end
  end
end
