# frozen_string_literal: true

module InstanceManagement
  module Core
    class AccountDataCloner
      include InstanceManagement::Constants
      include InstanceManagement::Core::Helpers::BoReferredEntity
      include InstanceManagement::InstanceConfigurationHelper
      include InstanceManagement::ExportHelperMethods
      include InstanceManagement::InternalInstanceConfig::Constants

      attr_accessor :source_account_id, :target_account_id, :source_account, :target_account, :detached_clone_request

      def clone(clone_params)
        target_account_id = clone_params[:cloned_instance].cloned_account_id
        source_account_id = Account.current.id
        self.source_account = Account.current
        ActsAsTenant.current_tenant = Account.current
        cloned_instance = clone_params[:cloned_instance]
        raise StandardError, "Source account and target account cannot be the same." if source_account_id == target_account_id
        self.detached_clone_request = cloned_instance.additional_data&.dig('detached_clone')
        source_account.users.find_by(email: clone_params[:current_user_email]).make_current
        config_set = compose_account_config_set(source_account_id, target_account_id, cloned_instance.id)

        if Account.current.er_sandbox_sdk?
          Rails.logger.info(
            "Remote services were initiated - skipping EXPORT & IMPORT - Source: #{source_account_id}, " \
              "Target: #{target_account_id}, ConfigSet: #{config_set.id}"
          )
          MicroserviceFlowService.update_services_meta(config_set)
          cloned_instance.populate_configuration_for_source_account(config_set.id)
        else
          export_bo_referred_entity(config_set)
          InstanceManagement::Core::DataExporter.new(target_account_id: target_account_id, config_set: config_set).perform

          SidekiqWorker.enqueue(InstanceManagement::DataImportWorker,
                                account_id: target_account_id,
                                source_account_id: source_account_id,
                                target_account_id: target_account_id,
                                cloned_instance_id: cloned_instance.id,
                                current_user_email: clone_params[:current_user_email],
                                export_config_set_id: config_set.id,
                                config_set_path: config_set.export_path,
                                config_set_name: config_set.name,
                                config_set_description: config_set.description,
                                workspace_api_name: config_set.workspace.api_name
          )
        end
      rescue => ex
        error_msg = "#{ex.message} backtrace:: #{ex.backtrace.join("\n")}"
        cloned_instance.update(status: InstanceManagement::ClonedInstance.statuses[:creation_error], last_error_msg: error_msg)
        Rails.logger.error "Failed to perform Account Data clone - #{source_account.id} with #{[ex.message, *ex.backtrace].join($/)}"
      ensure
        update_export_config_set_status(config_set, source_account) unless Account.current&.er_sandbox_sdk?
        ActsAsTenant.current_tenant = nil
      end

      private

      def compose_account_config_set(source_account_id, target_account_id, cloned_instance_id)
        workspace = Account.current.global_workspace_from_cache.make_current
        config_set = InstanceManagement::ConfigSet.find_or_create_by!(
          name: "Account Clone Config Set - #{source_account_id} - #{target_account_id}",
          operation_type: :export_set,
          operation_context: :clone_account,
          target_account_id: target_account_id,
          target_instance_id: cloned_instance_id,
          workspace_id: workspace.display_id ## TODO: workspace api_name or id
        )
        return config_set if config_set.initiated?

        config_set.bulk_save_items(global_config_set_items(workspace, config_set))

        Account.current.workspaces_from_cache.find_each do |workspace|
          next if workspace.global_workspace?
          workspace.make_current
          config_set.bulk_save_items(local_config_set_items(workspace, config_set))
        end

        config_set.initiated!
        Rails.logger.info "Composed config set for account clone - #{Account.current.id}"
        config_set
      end

      def global_config_set_items(workspace, config_set)
        config_set_items = []
        filtered_global_module_order.each do |module_type, module_config_data|
          puts "Adding Global Module #{module_type} items to config set"
          next if module_config_data[:remote]
          module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
          config_set_items.push(*prepare_config_set_items(workspace, config_set, module_type, module_handler))
        end
        config_set_items
      end

      def local_config_set_items(workspace, config_set)
        config_set_items = []
        filtered_local_module_order.each do |module_type, module_config_data|
          puts "Adding Local Module #{module_type} items to config set for workspace #{workspace.name}"
          next if module_config_data[:remote]
          module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
          config_set_items.push(*prepare_config_set_items(workspace, config_set, module_type, module_handler))
        end
        config_set_items
      end

      def prepare_config_set_items(workspace, config_set, module_type, module_handler)
        config_set_items = []
        module_scoper = module_handler.scoper
        execute_common_code = lambda do |config|
          next unless config.api_name # TODO: Handle Requester without email
          config_set_items << InstanceManagement::ConfigSetItem.new(
            config_set_id: config_set.id,
            entity_api_name: config.api_name,
            module_type: module_type,
            entity_type: module_scoper.try(:klass)&.try(:name) || '',
            title: config.try(:configuration_label) || config.try(:name) || config.try(:label) || config.try(:title),
            workspace_api_name: workspace.api_name
          )
        end
        if module_scoper.is_a?(Array)
          module_scoper.each(&execute_common_code)
        else
          module_scoper.find_each(&execute_common_code)
        end
        config_set_items
      end

    end
  end
end
