# frozen_string_literal: true
module InstanceManagementClient
  module DependentConfigurationUtil
    include InstanceManagementClient::ConfigurationUtil

    # Populate dependent configuration when instance config is not present
    # Handles both remote and local service modules
    def populate_dependent_configuration(dependency)
      service_module = InstanceServiceModuleMapping.live_modules.find_by(module_config_name: dependency[:module_type])
      return log_and_return_nil("Service module not found for #{dependency[:module_type]}") if service_module.blank?

      return handle_remote_service_module(service_module, dependency) if service_module.instance_service.is_remote?
      handle_local_service_module(dependency)
    rescue => e
      Rails.logger.error("Error in populate_dependent_configuration for dependency #{dependency.inspect}: #{e.message}")
      Rails.logger.error(e.backtrace.join("\n"))
      nil
    end

    private

    def handle_remote_service_module(service_module, dependency)
      inst_config_data = fetch_instance_config_from_sdk(service_module, dependency)
      return log_and_return_nil("Instance configuration not found in sdk for #{dependency}") if inst_config_data.blank?

      required_keys = %w(account_id model_id model_config model_namespace)
      missing_keys = required_keys - inst_config_data.keys.map(&:to_s)
      return log_and_return_nil("Instance configuration data: #{inst_config_data} :: required keys missing : #{missing_keys}") if missing_keys.present?

      save_instance_configuration(inst_config_data.with_indifferent_access)
    end

    def handle_local_service_module(dependency)
      entity = fetch_entity(dependency)
      return log_and_return_nil("Entity data not found for #{dependency}") unless entity

      Rails.logger.info("Populating config for #{dependency[:entity_type]} :: #{dependency[:entity_id]}")
      workspace = find_valid_workspace(entity)
      return nil unless workspace

      populate_entity_config(entity)
    end

    def fetch_entity(dependency)
      if formserv_modules?(dependency)
        ::InstanceManagement::Modules::Utils::FormservFieldProcessor.new(
          field_key: :id,
          field_value: dependency[:filter_conditions][:field_id],
          model_namespace: formserv_model_namespace(dependency),
          filter_conditions: dependency[:filter_conditions]
        ).execute
      else
        model = dependency[:entity_type].constantize
        model.where('id' => dependency[:entity_id]).limit(1).first
      end
    end

    def formserv_model_namespace(dependency)
      ::InstanceManagement::Constants::FORMSERV_CHOICE_PARENT_MAP[dependency[:entity_type]] || dependency[:entity_type]
    end

    def formserv_modules?(dependency)
      ::InstanceManagement::Constants::FORMSERV_MODELS.include?(dependency[:entity_type])
    end

    def find_valid_workspace(entity)
      workspace_id = entity.try(:workspace_id) || Account.current.global_workspace_from_cache.display_id
      workspace = Account.current.workspaces.find_by(display_id: workspace_id)
      return nil if workspace.blank? || workspace.archived?
      workspace
    end

    def populate_entity_config(entity)
      return nil unless entity.respond_to?(:populate_config)
      entity.populate_config = true
      entity.populate_configuration if should_populate_configuration?(entity)
      entity.configuration
    end

    def should_populate_configuration?(entity)
      entity.respond_to?(:populate_configuration?) && entity.populate_configuration?
    end

    def fetch_instance_config_from_sdk(service_module, dependency)
      params_data = sdk_params_body(dependency)
      response = service_module.instance_service.fetch_instance_config_data(params_data)
      response_code = response[:code]
      Rails.logger.info("Instance config data response: #{response[:body]} :: #{response_code}")
      return response[:body] if response_code.eql?(200)

      err_msg = "Error while fetching instance configuration data from SDK : #{response_code}"
      Rails.logger.error(err_msg)
      raise(err_msg) if response_code >= 500
      nil
    end

    def sdk_params_body(dependency)
      {
        account_id: Account.current.id,
        user_id: User.current&.id,
        mod_namespace: dependency[:entity_type],
        find_by: 'id',
        value: dependency[:entity_id],
        workspace_id: dependency[:workspace_id]
      }
    end

    def log_and_return_nil(message)
      Rails.logger.error(message)
      nil
    end
  end
end
