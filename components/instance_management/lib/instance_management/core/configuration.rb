# frozen_string_literal: true

module InstanceManagement
  module Core
    class Configuration
      include InstanceManagement::Constants
      attr_reader :model_class
      attr_accessor :import_status, :operation_context, :unresoved_dependencies, :source_account_id, :source_workspace, :instance_config_ids_tracker

      BATCH_SIZE = 500

      def scoper
        raise NotImplementedError
      end

      def find_configs_by_api_names(api_names)
        items = scoper
        if items.is_a?(Array)
          items.select { |item| api_names.include?(item.safe_send(:entity_api_name)) }.index_by(&:api_name)
        else
          items.where(api_name: api_names).index_by(&:api_name)
        end
      end

      def find_config_by_api_name(api_name, workspace = Workspace.current)
        items = scoper
        if items.is_a?(Array)
          items.find { |item| api_name.eql?(item.safe_send(:entity_api_name)) }
        else
          items.find_by(api_name: api_name)
        end
      end

      def find_child_config_by_api_name(module_type, api_name, workspace = Workspace.current)
        Rails.logger.info "CHILD_CONFIGURATION_NOT_IMPLEMENTED #{workspace.api_name} - #{module_type} - #{api_name} in #{self.class.name}"
        nil
      end

      def export(model)
        raise NotImplementedError
      end

      def dependencies(model)
        raise NotImplementedError
      end

      def import(record, api_name, model_hash, import_options = {})
        raise NotImplementedError
      end

      def resolve_by_shared_module_type(api_name, workspace)
        nil
      end

      def sync_configuration_cache(entity_api_name, model_id, model)
        Workspace.current.cache_configuration(self.class.name.demodulize.to_sym, entity_api_name, model_id)
      end

      def post_import_changes
        # defined for clearing cache or other activities post import in respective modules.
        Workspace.current.init_configuration_cache
      end

      def post_item_import
        # defined for clearing cache or other activities post each config set line item import in respective modules.
      end

      def from_sync?(operation_context)
        operation_context == InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      end

      def fetch_workspace_id(ws_api_name)
        workspace = Account.current.workspaces_from_cache.detect { |ws| ws.api_name == ws_api_name }
        raise InstanceManagement::Exceptions::CustomException, "Workspace missing #{ws_api_name}" if workspace.blank?
        workspace.display_id
      end

      def internal_url(config)
        ActsAsTenant.current_tenant = Account.current
        raise InstanceManagement::Exceptions::CustomException, "Model class missing for - #{config.inspect}" if config&.entity_type.blank?
        model_class = InstanceManagement::Modules.const_get(config.entity_type)
        workspace_id = fetch_workspace_id(config.workspace_api_name)
        return fallback_url(workspace_id) if InstanceManagement::InstanceModulesConfiguration.formserv_configurations.include?(config.module_type)
        model = find_model_instance(model_class, config, workspace_id)
        model ? construct_hyperlink(model) : fallback_url(workspace_id)
      end

      def configuration_label(config)
        config.title
      end

      def find_model_instance(model_class, config, workspace_id)
        workspace_condition = workspace_based_condition if defined?(workspace_based_condition)
        workspace_condition ||= model_class.column_names.include?('workspace_id') ? { workspace_id: workspace_id } : {}
        model_class.find_by({ api_name: config.entity_api_name }.merge(workspace_condition))
      end

      def populate_all_configuration
        batch_populate_configurations(scoper)
      end

      def batch_populate_configurations(records)
        records.in_batches(of: BATCH_SIZE) do |batch_records|
          first_record = batch_records.first
          next unless first_record.class.respond_to?(:bulk_populate_configuration, true)
          first_record.class.safe_send(:bulk_populate_configuration, batch_records)
        end
      end

      def verify_all_configurations
        verify_in_batches(scoper)
        instance_config_ids_tracker
      end

      def verify_in_batches(collections)
        if collections.is_a?(Array)
          collections.each do |record|
            validate_configuration(record)
          end
        else
          collections.find_in_batches(batch_size: 100) do |batch|
            batch.each do |record|
              validate_configuration(record)
            end
          end
        end
      end

      # rubocop:disable all
      # :nocov:
      def validate_configuration(record)
        self.instance_config_ids_tracker ||= []
        
        return unless record.respond_to?(:populate_configuration) && record.send(:configuration_allowed?)

        if (record.respond_to?(:delete_configuration?) && record.send(:delete_configuration?)) || (record.respond_to?(:deleted?) && record.send(:deleted?))
          ::Utils::TaggedLogger.info("record: #{record.inspect}", Workspace.current&.display_id, record.send(:configuration_name), 'SOFT_DELETED_RECORD', self.class.name, 'Verification')
          return
        end

        if record.configuration.present?
          self.instance_config_ids_tracker << record.configuration.id
          return
        end

        ::Utils::TaggedLogger.info("record: #{record.inspect}", Workspace.current&.display_id, record.send(:configuration_name), 'MISSED_TO_POPULATE', self.class.name, 'Verification')

        if record.api_name.blank?
          ::Utils::TaggedLogger.info("record: #{record.inspect}", Workspace.current&.display_id, record.send(:configuration_name), 'API_NAME_MISSED', self.class.name, 'Verification')
          return
        end

        record.safe_send(:populate_configuration)
        configuration_created = record.configuration.present?

        self.instance_config_ids_tracker << record.configuration.id if configuration_created
        ::Utils::TaggedLogger.info("record: #{record.inspect}", Workspace.current&.display_id, record.send(:configuration_name), 'RECTIFY', "#{configuration_created ? 'SUCCESS' : 'FAILED'}", self.class.name, 'Verification')
      end
      # :nocov:
      # rubocop:enable all

      def populate_dependencies
        records = scoper
        if records.is_a?(Array)
          records.each_slice(BATCH_SIZE) { |batch_records| populate_batch_dependencies(batch_records) }
        else
          records.in_batches(of: BATCH_SIZE) { |batch_records| populate_batch_dependencies(batch_records) }
        end
      end

      def populate_batch_dependencies(batch_records)
        first_record = batch_records.first
        return unless first_record.class.respond_to?(:bulk_populate_dependencies, true)
        first_record.class.safe_send(:bulk_populate_dependencies, batch_records)
      end

      def workspace_config_migration?
        InstanceManagement::ConfigSet.operation_contexts[:workspace_migration].eql?(operation_context)
      end

      private

      def import_result(status, model)
        self.import_status ||= status
        [InstanceManagement::ConfigSetItem.statuses[import_status], model.id, model, unresoved_dependencies]
      end

      def mark_partially_completed_status(workspace, module_type, api_name)
        self.import_status = :partially_completed
        self.unresoved_dependencies ||= []
        self.unresoved_dependencies << { workspace_api_name: workspace.api_name, module_type: module_type, api_name: api_name }
        Rails.logger.info "Unable to resolve #{module_type} - #{api_name} in #{self.class.name}"
      end

      def resolve_remote_config(field_name, field_value, options = {})
        return field_value if field_value.blank? || field_value.is_a?(String)

        field_value = field_value.deep_symbolize_keys
        config_mapping = InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP[field_name.to_sym]&.dup
        return nil if config_mapping.blank?

        options[:module_type] = config_mapping[:module_type]
        options[:entity_type] = config_mapping[:entity_type]
        options[:workspace_api_name] = field_value[:workspace_api_name]

        resolve_remote(field_value[:api_name], options)
      end

      def resolve_remote(api_name, options = {})
        return nil if api_name.blank?
        return nil unless valid_remote_options?(options)

        setup_options_for_sync(options)
        module_type, entity_type, workspace_api_name = extract_remote_params(options)

        workspace = find_and_validate_workspace(workspace_api_name, module_type, api_name, entity_type, options)
        return nil unless workspace
        return api_name if should_skip_resolve?(module_type, api_name, entity_type, options)

        resolve_remote_result(workspace, module_type, entity_type, api_name, options)
      end

      private

      def setup_options_for_sync(options)
        # save stale data for clone hence adding this
        options[:save_partially_completed] = true unless selective_sync?
      end

      def valid_remote_options?(options)
        options[:module_type].present? && options[:entity_type].present? && options[:workspace_api_name].present?
      end

      def extract_remote_params(options)
        [options[:module_type], options[:entity_type], options[:workspace_api_name]]
      end

      def find_and_validate_workspace(workspace_api_name, module_type, api_name, entity_type, options)
        workspace = InstanceManagement::Utils.ws_by_api_name(workspace_api_name)
        if workspace.blank?
          log_workspace_not_found(module_type, api_name, entity_type, options)
          return nil if options[:allow_missing_workspace].present?
        end
        workspace
      end

      def log_workspace_not_found(module_type, api_name, entity_type, options)
        ::Utils::TaggedLogger.info(
          "message = workspace not found during api_name resolution | module_type = #{module_type.inspect} | api_name = #{api_name.inspect} | entity_type = #{entity_type.inspect} | options = #{options.inspect}",
          'WorkspaceNotFound',
          'ConfigurationResolve'
        )
      end

      def should_skip_resolve?(module_type, api_name, entity_type, options)
        skip = skip_resolve?(Workspace.current, module_type, api_name)
        log_skip_resolve_check(module_type, api_name, entity_type, skip, options)
        skip
      end

      def log_skip_resolve_check(module_type, api_name, entity_type, skip_result, options)
        ::Utils::TaggedLogger.info(
          "api_name = #{api_name.inspect} | module_type = #{module_type.inspect} | entity_type = #{entity_type.inspect} | skip_resolve? = #{skip_result.inspect} | options = #{options.inspect}",
          'SkipResolveList',
          'Resolve'
        )
      end

      def resolve_remote_result(workspace, module_type, entity_type, api_name, options)
        result = resolve_from_local_workspace_cache(workspace, module_type, api_name)
        result ||= resolve_data_remotely(workspace, module_type, entity_type, api_name)
        return normalize_result(result) if result

        handle_missing_dependency(workspace, module_type, api_name, options)
      end

      def normalize_result(result)
        (result == result.to_i.to_s) ? result.to_i : result
      end

      def handle_missing_dependency(workspace, module_type, api_name, options)
        raise InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration', workspace.api_name, module_type, api_name) if selective_sync? && !options[:save_partially_completed]
        mark_partially_completed_status(workspace, module_type, api_name) unless options[:no_retry]
        nil
      end

      public

      def resolve_data_remotely(workspace, module_type, model_namespace, api_name)
        return nil if model_namespace.blank? || module_type.blank?

        service_module = InstanceServiceModuleMapping.live_modules.find_by(module_config_name: module_type)
        return nil if service_module.blank?

        instance_service = service_module.instance_service
        return nil if instance_service.blank? || !instance_service.is_remote?

        # Fetch entity data from remote service using api_name
        field_args = { source_by: :api_name, source_value: api_name, field_name: :id }
        Rails.logger.info("RESOLVE_DATA_REMOTELY: workspace=#{workspace.api_name}, module_type=#{module_type}, api_name=#{api_name}, namespace=#{model_namespace}")

        result = instance_service.resolve_field_to_value(model_namespace, field_args)
        Rails.logger.info("RESOLVE_DATA_REMOTELY_RESULT: #{result}")

        result
      rescue => e
        Rails.logger.error("Error in resolve_data_remotely: #{e.message}")
        Rails.logger.error(e.backtrace.join("\n"))
        nil
      end

      def resolve(module_type, api_name, options = {})
        return api_name if api_name.blank?

        # save stale data for clone hence adding this
        options.merge!({ save_partially_completed: true }) unless selective_sync?

        api_name =  api_name + '_' + Workspace.current.api_name if workspace_config_migration? && module_type.to_s.to_sym == :AgentGroupConfiguration

        workspace = nil
        if options[:workspace_api_name]
          workspace = InstanceManagement::Utils.ws_by_api_name(options[:workspace_api_name])
        else
          workspace = Workspace.current
        end
        if workspace.blank?
          ::Utils::TaggedLogger.info("message = workspace not found during api_name resolution | module_type = #{module_type.inspect} "\
            "| api_name = #{api_name.inspect} | options = #{options.inspect}", 'WorkspaceNotFound', 'ConfigurationResolve')

          return if options[:allow_missing_workspace].present?
        end

        sr = skip_resolve?(workspace, module_type, api_name)
        ::Utils::TaggedLogger.info("api_name = #{api_name.inspect} | module_type = #{module_type.inspect} | skip_resolve? = #{sr.inspect} | options = #{options.inspect}", 'SkipResolveList', 'Resolve')
        return api_name if sr

        result = resolve_from_local_workspace_cache(workspace, module_type, api_name)
        result ||= resolve_from_global_workspace_cache(module_type, api_name)
        ## Fallback from Data
        result ||= resolve_from_data(workspace, module_type, api_name)
        return (result == result.to_i.to_s) ? result.to_i : result if result

        raise InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration', workspace.api_name, module_type, api_name) if selective_sync? && !options[:save_partially_completed]
        mark_partially_completed_status(workspace, module_type, api_name) unless options[:no_retry] # config_set_items with partially completed status will under retry to resync the missing dependencies
        return nil
      end

      # if needed handle custom message based on error_key
      def with_error_handling(error_key)
        yield
      rescue InstanceManagement::Exceptions::MissingDependencyException
        error_message = case error_key
        when :workspace_not_present
          I18n.t(:'flash.agents.workspace_not_present')
        else
          I18n.t(:'activerecord.errors.models.instance_management/config_set.system_failed')
        end
        raise InstanceManagement::Exceptions::ImportValidationException.new(error_message)
      end

      #### Private - Don't use in configuration handlers.

      def resolve_from_local_workspace_cache(workspace, module_type, api_name)
        workspace.fetch_configuration(module_type, api_name)
      end

      def resolve_from_global_workspace_cache(module_type, api_name)
        Account.current.global_workspace_from_cache.fetch_configuration(module_type, api_name)
      end

      def resolve_from_data(workspace, module_type, api_name)
        Rails.logger.info "RESOLVE-CACHE-MISS #{workspace.api_name} - #{module_type} - #{api_name} in #{self.class.name}"

        result = resolve_from_configuration(workspace, module_type, api_name)
        return result.entity_id if result.present?
        Rails.logger.info "INSTANCE_CONFIGURATION_POPULATION_MISS #{workspace.api_name} - #{module_type} - #{api_name} in #{self.class.name}"

        configuration = InstanceManagement::InstanceModulesConfiguration.instance_configurations[module_type.to_s]
        if configuration.blank?
          Rails.logger.error("Invalid_Configuration_Module_for_Resolve #{module_type}")
          return nil
        elsif configuration[:parent].present?
          parent_module_handler = InstanceManagement::Core::ModuleFactory.get_handler(configuration[:parent])
          parent_module_handler.find_child_config_by_api_name(module_type, api_name, workspace)
        else
          module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
          raise "No Configuration handler found for #{module_type}" unless module_handler
          result = module_handler.resolve_by_shared_module_type(api_name, workspace)
          result ||= module_handler.find_config_by_api_name(api_name, workspace)&.id
          return result
        end
      end

      def resolve_from_configuration(workspace, module_type, api_name)
        if only_local(module_type)
          workspace.configurations.find_by(module_type: module_type, entity_api_name: api_name)
        else
          workspace.all_configurations.find_by(module_type: module_type, entity_api_name: api_name)
        end
      end

      def only_local(module_type)
        return false if module_type == 'ItilSharedPicklistConfiguration'
        InstanceManagement::InstanceModulesConfiguration.instance_configurations.dig(module_type.to_s, :global).blank?
      end

      def selective_sync?
        InstanceManagement::ConfigSet.operation_contexts[:selective_sync].eql?(operation_context)
      end

      def account_clone?
        InstanceManagement::ConfigSet.operation_contexts[:clone_account].eql?(operation_context)
      end

      def skip_resolve_list(account_id, workspace, module_type)
        workspace.fetch_skip_resolve_list(account_id, module_type)
      end

      # skip resolve incase of enum and deleted reference
      def skip_resolve?(workspace, module_type, api_name)
        workspace = source_workspace if workspace_config_migration?
        skip_resolve_list(source_account_id , workspace, module_type)&.include?(api_name)
      end

      def construct_hyperlink(_model)
        # defined in respective modules.
      end

      def fallback_url(_workspace_id)
        # defined in respective modules.
      end
    end
  end
end
