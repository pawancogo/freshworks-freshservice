# frozen_string_literal: true
module InstanceManagement
  module Helper
    module StoreDependenciesUtil
      DEPENDENCIES_BULK_SAVE_BATCH = 250
      CLONE_TYPE = 'clone'.freeze
      IMC_SYSTEM_USER_ID = -1

      def setup_tenant_context(meta)
        if meta[:account_id].blank?
          Rails.logger.error 'Store Dependencies worker :: No account id present in the args'
          return false
        end

        Account.fetch_by_id(meta[:account_id].to_i).make_current
        ActsAsTenant.current_tenant = Account.current

        if meta[:user_id].blank?
          Rails.logger.error 'Store Dependencies worker :: No user id present in the args'
          return false
        end

        user_id = meta[:user_id]
        user = (user_id == IMC_SYSTEM_USER_ID) ? Account.current.system_user_from_cache : Account.current.users.find(user_id)
        user&.make_current
        true
      end

      def setup_instance_variables(args)
        @flow_type = args[:flow_type]
        @model_data = args[:model_data] || {}
        @sandbox_data = args[:sandbox_data] || {}
        @config_set_id = args[:config_set_id]
        @account_id = args[:account_id]
        @service_id = args[:service_id]
        @sandbox_payload = { model_data: @model_data, sandbox_data: @sandbox_data }
      end

      def build_dependencies_list(record)
        dependency_list = []
        record.dig(:sandbox_data, :api_markers)&.each do |marker|
          next unless marker[:marker_type].to_i == 0 && !marker[:skip_dependency]

          dependency = {
            workspace_id: marker[:workspace_id] || Account.current.global_workspace_from_cache.display_id,
            entity_type: marker[:model_namespace],
            entity_id: marker[:source_value],
            module_type: marker[:model_config],
            marker_id: marker[:marker_id]
          }
          dependency[:filter_conditions] = marker[:filter_conditions] if marker[:filter_conditions].present?
          dependency_list << dependency
        end

        dependency_list
      end

      def clean_up_old_dependencies(dependent_config_ids)
        InstanceManagement::InstanceConfigurationDependency.where(configuration_id: @parent_inst_config.id)
                                                           .where.not(dependent_configuration_id: dependent_config_ids).map(&:destroy)
      end

      def build_dependency_hash(dependent_config_ids, configuration_id)
        dependent_config_ids.compact.map do |dependent_id|
          {
            configuration_id: configuration_id,
            dependent_configuration_id: dependent_id,
            account_id: Account.current.id
          }
        end
      end

      # Create or find a config_set_item record for the given instance_config
      def find_or_initialize_config_set_item(instance_config, config_set_id)
        # This is our "unique" set of fields:
        # (account_id, config_set_id, workspace_api_name, module_type, entity_api_name)
        item = InstanceManagement::ConfigSetItem.find_or_initialize_by(
          account_id:          instance_config.account_id,
          config_set_id:       config_set_id,
          workspace_api_name:  instance_config.workspace_api_name,
          module_type:         instance_config.module_type,
          entity_api_name:     instance_config.entity_api_name
        )

        # If new record, fill in other fields
        if item.new_record?
          item.entity_id = instance_config.entity_id
          item.entity_type = instance_config.entity_type
          item.title = instance_config.title
          item.status = InstanceManagement::ConfigSetItem.statuses[:not_processed]
          item.save!
        end
        item
      rescue => e
        Rails.logger.error("Error while fetching/creating config_set_item: #{e.message}")
        raise(e)
      end

      def bulk_save_dependencies(dependencies_hash)
        # We are using active record import, we don't have callbacks for now.
        # When callbacks are introduced, we should explicitly call them.

        dependencies_hash.each_slice(DEPENDENCIES_BULK_SAVE_BATCH) do |dep_batch|
          ActiveRecord::Base.transaction(**transaction_options) do
            result = InstanceManagement::InstanceConfigurationDependency.import(dep_batch, on_duplicate_key_ignore: true, transaction: false)
            if dep_batch.size != result.num_inserts
              Rails.logger.info "Total records inserted: #{result.num_inserts}"
              Rails.logger.info "Total failed records: #{dep_batch.size - result.num_inserts}"
            end
          end
        rescue => e
          Rails.logger.error("Error occurred during bulk save dependencies: #{e.message}")
          raise e
        end
      end

      def transaction_options
        if Rails.env.test?
          { requires_new: true }
        else
          { isolation: :read_committed, requires_new: true }
        end
      end

      def save_instance_config_mapping(dependent_config_ids)
        dependency_hash = build_dependency_hash(dependent_config_ids, @parent_inst_config.id)
        bulk_save_dependencies(dependency_hash)
      end

      def can_process_clone_data?
        service_module_mapping = InstanceServiceModuleMapping.remote_modules.find_by(module_name: @parent_inst_config.entity_type, module_config_name: @parent_inst_config.module_type)
        if service_module_mapping.present? && service_module_mapping.module_config_data['copy_only_referred'].present?
          Rails.logger.info("Skipping clone data storage for copy_only_referred module :: #{@parent_inst_config.module_type}")
          return false
        end

        res = clone? && @config_set_id.present?
        cs = InstanceManagement::ConfigSet.find_by(id: @config_set_id)
        if cs
          res && !cs.configuration_set?
        else
          res
        end
      end

      def clone?
        @flow_type == CLONE_TYPE
      end
    end
  end
end
