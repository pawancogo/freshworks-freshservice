# frozen_string_literal: true
module InstanceManagement
  module Helper
    class BulkComputeDependencies < InstanceManagement::ComputeDependenciesWorker
      DEPENDENCIES_BULK_SAVE_BATCH = 250

      def perform(args)
        ActsAsTenant.current_tenant = Account.current
        Rails.logger.info("BulkComputeDependencies::Args - #{args&.inspect}")
        records = InstanceManagement::InstanceConfiguration.where(account_id: Account.current.id, module_type: args[:module_types], entity_api_name:  args[:entity_api_names], workspace_api_name:  args[:workspace_api_names])
        records.each do |configuration|
          process_config_data(configuration)
        rescue => exception
          handle_dependency_error(exception, configuration.id, configuration.entity_type)
        end
      end

      private

      def process_config_data(configuration)
        set_current_workspace(configuration)

        model = find_model(configuration)
        return unless model

        export_hash = dependencies(model) || {}
        create_configuration_dependencies(export_hash[:dependencies], configuration) if export_hash[:dependencies].present?
      end
    end
  end
end
