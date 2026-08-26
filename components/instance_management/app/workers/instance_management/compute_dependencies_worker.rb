# frozen_string_literal: true
module InstanceManagement
  class ComputeDependenciesWorker < BaseWorker
    sidekiq_options queue: :im_dependency_population, retry: 3
    DEPENDENCIES_BULK_SAVE_BATCH = 250

    def perform(args)
      ActsAsTenant.current_tenant = Account.current
      configuration = find_instance_configuration(args[:configuration_id])
      return if configuration.blank? || InstanceManagement::InstanceModulesConfiguration.instance_configurations.dig(configuration.module_type, :remote)
      set_current_workspace(configuration)

      model = find_model(configuration)
      return unless model

      parent_configuration_ids = append_parent_configurations(configuration, args[:parent_configuration_ids] || [])
      export_hash = dependencies(model) || {}
      create_configuration_dependencies(export_hash[:dependencies], configuration, parent_configuration_ids)
    rescue => exception
      handle_dependency_error(exception, configuration.id, configuration&.entity_type)
    end

    private

    def append_parent_configurations(configuration, parent_configuration_ids)
      parent_configuration_ids << configuration.id
      parent_configuration_ids
    end

    def set_current_workspace(configuration)
      workspaces = Account.current.workspaces_from_cache.index_by(&:api_name)
      workspaces[configuration.workspace_api_name].make_current
    end

    def find_instance_configuration(configuration_id)
      Account.current.instance_configurations.find_by(id: configuration_id)
    end

    def find_model(configuration)
      module_handler = InstanceManagement::Core::ModuleFactory.get_handler(configuration.module_type)
      module_handler.find_config_by_api_name(configuration.entity_api_name)
    end

    def create_configuration_dependencies(dependencies, configuration, parent_configuration_ids = [])
      dependencies ||= []
      Rails.logger.info("dependencies:: #{dependencies.inspect}")
      existing_dependency_ids = configuration.dependencies.collect(&:dependent_configuration_id)
      modified_dependencies = []
      dependencies.uniq.each do |dependency|
        next if dependency.blank?
        modified_dependencies = InstanceManagementClient::ConfigurationDependency.new({ dependency: dependency, model_class: configuration.entity_type, configuration: configuration, modified_dependencies: modified_dependencies, parent_configuration_ids: parent_configuration_ids }).create
      end
      dependency_to_add = modified_dependencies - existing_dependency_ids
      bulk_save_dependencies(build_dependency_hash(dependency_to_add, configuration.id))
      Rails.logger.info("modified_dependencies:: #{modified_dependencies.inspect}")
      dependency_to_remove = existing_dependency_ids - modified_dependencies
      configuration.dependencies.where(dependent_configuration_id: dependency_to_remove).destroy_all
    end

    def bulk_save_dependencies(dependencies_hash)
      dependencies_hash.each_slice(DEPENDENCIES_BULK_SAVE_BATCH) do |dep_batch|
        InstanceManagement::InstanceConfigurationDependency.import(dep_batch, on_duplicate_key_ignore: true)
      rescue => e
        Rails.logger.error("Error occurred during bulk save dependencies: #{e.message}")
      end
    end

    def build_dependency_hash(dependency_to_add, configuration_id)
      dependency_to_add.map do |dep|
        {
          configuration_id: configuration_id,
          dependent_configuration_id: dep,
          account_id: Account.current.id
        }
      end
    end

    def handle_dependency_error(exception, configuration_id, entity_type)
      log("Message: #{exception.message}, Backtrace: #{exception.backtrace}", 'COMPUTE_DEPENDENCIES_ERROR', 'DEPENDENCY_WORKER')
      Rails.logger.error("Dependency computation failed for account_id: #{Account.current.id} configuration_id: #{configuration_id} entity_type: #{entity_type}")
    end

    def dependencies(model)
      model_blueprint = find_blueprint(model)
      Rails.logger.info("IM_DEPENDENCY blueprint: #{model_blueprint.inspect}")
      Rails.logger.info("IM_DEPENDENCY:: Blueprint is not present for #{model.class.name}") if model_blueprint.nil?
      # temp code till view is implemented for all modules.
      begin
        model_blueprint&.render_as_hash(model, view: :config_dependencies)
      rescue Blueprinter::BlueprinterError
        nil
      rescue => e
        log("Model: #{model.inspect}, Message: #{e.message}, Backtrace: #{e.backtrace}", 'MODEL_BLUEPRINT_ERROR', 'DEPENDENCY_WORKER')
        nil
      end
    end

    def find_blueprint(model)
      if defined?(model.blueprinter)
        model.blueprinter
      elsif model.class.try(:blueprint)
        model.class.blueprint
      elsif defined?("#{model.class.name}Blueprint".constantize)
        "#{model.class.name}Blueprint".safe_constantize
      end
    end

    def log(message, *additional_tags)
      tags = [Account.current.try(:id), Workspace.current.try(:display_id)]
      tags.concat(additional_tags)
      Rails.logger.tagged(*tags) do
        Rails.logger.info(message)
      end
    end
  end
end
