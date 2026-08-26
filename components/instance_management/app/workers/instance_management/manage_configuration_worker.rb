# frozen_string_literal: true

# SidekiqWorker.enqueue(InstanceManagement::ManageConfigurationWorker, {
#     account_id: Account.current.id,
#     acts_as_tenant: true,
#     action: :populate
# })

module InstanceManagement
  class ManageConfigurationWorker < BaseWorker
    include InstanceManagement::InternalInstanceConfig::Constants

    sidekiq_options queue: :im_configuration_population, retry: 3

    def perform(args)
      return unless Account.current.instance_management_feature_enabled? || Account.current.im_detached_clone?

      ActsAsTenant.current_tenant = Account.current
      safe_send("#{args[:action]}_config", args)
      Rails.logger.info('IM_CLONE Instance Configuration completed')
    end

    def populate_config(args = {})
      # Clear existing configurations
      Account.current.instance_configurations.in_batches.delete_all
      Account.current.instance_configuration_dependencies.in_batches.delete_all

      if Account.current.er_sandbox_sdk?
        config_set = InstanceManagement::ConfigSet.find_by(id: args[:config_set_id])
        monolithic_service_id = InstanceService.itil_desk_service.pick(:id) if config_set.present?

        MicroserviceFlowService.update_microservice_status({
          config_set: config_set,
          service_id: monolithic_service_id,
          new_status: STATUS[:CONFIGURATION_SYNC_STARTED]
        })

        Workspace.find_by(display_id: config_set.workspace_id).make_current
        Account.current.users.find_by(id: config_set.created_by).make_current
        MicroserviceFlowService.initiate_remote_clones(config_set, CLONE_TYPES[:CONFIGURATION_META])
      end

      # populating global configurations
      gws = Account.current.global_workspace_from_cache.make_current
      handler_modules = InstanceManagement::InstanceModulesConfiguration.global_configurations.select { |_module_name, options| options[:parent].blank? }
      populate_configurations(handler_modules)

      operation_type = Workspace.single_workspace_mode ? :remove_configuration : :populate_configuration
      gws.pop_rem_ws_field_configs(operation_type)

      # populating local configurations
      Account.current.workspaces_from_cache.each do |workspace|
        next if workspace.global_workspace?
        workspace.make_current
        handler_modules = InstanceManagement::InstanceModulesConfiguration.local_configurations.select { |_module_name, options| options[:parent].blank? }
        populate_configurations(handler_modules)
      end

      MigrationService::Steps::OrganizeWs::PopulateImConfiguration.new(Account.current).verify

      if Account.current.er_sandbox_sdk?
        config_set = InstanceManagement::ConfigSet.find_by(id: args[:config_set_id])
        monolithic_service_id = InstanceService.itil_desk_service.pick(:id) if config_set.present?

        MicroserviceFlowService.update_microservice_status({
            config_set: config_set,
            service_id: monolithic_service_id,
            new_status: STATUS[:CONFIGURATION_SYNCED]
        })
      else
        # Dependencies population after Instance configuration population
        SidekiqWorker.enqueue(InstanceManagement::DependencyCalculatorWorker, {
                                account_id: Account.current.id,
                                acts_as_tenant: true,
                                action: :populate
        })
      end
    end

    # Populate configurations for given handler modules
    def populate_configurations(handler_modules)
      handler_modules.each do |module_type, module_config_data|
        next if module_type == 'AccountAdditionalConfiguration'
        begin
          ::Utils::TaggedLogger.info('message = Population of configuration Started', module_type, 'POPULATE_CONFIGURATION', 'START')
          module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
          # we can ignore configuration population in clone , because configuration for those models will be pushed via SDK
          remote_module = Account.current.er_sandbox_sdk? && !!module_config_data[:remote]
          if remote_module
            ::Utils::TaggedLogger.info('message = Population of configuration Skipped due to remove service', module_type, 'POPULATE_CONFIGURATION', 'END')
          else
            module_handler.safe_send(:populate_all_configuration)
            ::Utils::TaggedLogger.info('message = Population of configuration Completed', module_type, 'POPULATE_CONFIGURATION', 'END')
          end
        rescue => e
          ::Utils::TaggedLogger.info("exception: #{e.message}", module_type, 'POPULATE_CONFIGURATION', 'Exception')
          ::Utils::TaggedLogger.info("e.backtrace: #{e.backtrace.join("\n")}", module_type, 'POPULATE_CONFIGURATION', 'Exception')
        end
      end
    end

    def remove_config(args)
      Account.current.instance_configurations.in_batches.delete_all
      Account.current.instance_configuration_dependencies.in_batches.delete_all
      Account.current.cloned_instance.account_created! if args[:status_update]
    end
  end
end
