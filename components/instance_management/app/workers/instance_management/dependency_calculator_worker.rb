# frozen_string_literal: true
module InstanceManagement
  class DependencyCalculatorWorker < BaseWorker
    include InstanceManagement::InstanceConfigurationHelper
    sidekiq_options queue: :im_bulk_dependency_population, retry: 3

    def perform(args)
      safe_send("#{args[:action]}_dependencies")
      Rails.logger.info('IM_CLONE_DEPENDENCY Computation completed')
    end

    def populate_dependencies
      begin
        # populating global dependencies
        Account.current.global_workspace_from_cache.make_current
        calculate_dependencies(InstanceManagement::InstanceModulesConfiguration.global_configurations)

        # populating local dependencies
        Account.current.workspaces_from_cache.each do |workspace|
          next if workspace.global_workspace?
          workspace.make_current
          calculate_dependencies(InstanceManagement::InstanceModulesConfiguration.local_configurations)
        end
        # POV to identify if configuration and dependency population is completed.
        Account.current.cloned_instance.completed!
      rescue => e
        update_status_in_cloned_instance
        Rails.logger.info "Exception during DependencyCalculatorWorker:: #{e.message} \n #{e.backtrace}"
      end
    end

    def calculate_dependencies(handler_modules)
      handler_modules = transform_feature_config(handler_modules.deep_dup)
      excluded_configurations = %w[UserConfiguration AgentConfiguration]
      handler_modules.each do |module_type, options|
        next unless options[:has_dependency] || excluded_configurations.include?(module_type)
        next if options[:remote]
        begin
          module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
          module_handler.safe_send(:populate_dependencies)
        rescue => e
          Rails.logger.info "Population of dependencies failed for module_type: #{module_type.inspect} with exception: #{e.message} \nBacktrace: #{e.backtrace.join("\n")}"
        end
      end
    end

    def update_status_in_cloned_instance
      cloned_instance = Account.current.current_instance
      cloned_instance.additional_data ||= {}
      cloned_instance.additional_data[:im_clone_dependency] = :failed
      # using sneaky save to avoid callback
      cloned_instance.update_columns(additional_data: cloned_instance.additional_data)
    end
  end
end
