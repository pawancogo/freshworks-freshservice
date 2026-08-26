# frozen_string_literal: true
module InstanceManagement
  class StoreDependenciesWorker < BaseWorker
    include InstanceManagementClient::ConfigurationUtil
    include InstanceManagementClient::RedisUtil
    include InstanceManagementClient::DependentConfigurationUtil
    include InstanceManagement::Core::Helpers::StorageHelper
    include InstanceManagement::InstanceConfigurationHelper
    include InstanceManagement::Helper::StoreDependenciesUtil
    include InstanceManagement::InternalInstanceConfig::Constants

    sidekiq_options queue: :sandbox_management, retry: 3
    sidekiq_retry_in do |count|
      (2**count) * 10 # 10s, 20s, 40s
    end

    sidekiq_retries_exhausted do |job, exception|
      sidekiq_retry_handler(job, exception)
    end

    # sample payload
    # { configuration_id: 1, dependencies: [
    # { workspace_id: 10, entity_type: 'User', entity_id: 1, module_type: 'UserConfiguration', is_marker: true },
    # { workspace_id: 10, entity_type: 'User', entity_id: 1, module_type: 'UserConfiguration', entity_api_name: 'sample_freshworks_com' },
    # ] }
    def perform(args)
      args.deep_symbolize_keys!
      @unique_file_string = "#{(Time.now.to_f * 1000).to_i}-#{SecureRandom.hex(4)}"
      @config_set_item_ids = []
      Rails.logger.info "Store Dependencies worker :: args: #{args.to_json}"

      return unless setup_tenant_context(args[:additional_meta])

      args[:records].each { |record| process_record(record, args[:additional_meta]) }
    rescue => e
      Rails.logger.error("Store Dependencies worker :: Error: #{e.message}")
    ensure
      store_json_data_dump(args[:additional_meta])
      mark_config_set_items_completed_in_bulk if @config_set_item_ids.present?
      ActsAsTenant.current_tenant = nil
    end

    private

    def store_json_data_dump(meta)
      return if meta[:flow_type] != CLONE_TYPE || meta[:config_set_id].blank?

      config_set = InstanceManagement::ConfigSet.find_by(id: meta[:config_set_id])
      if config_set.blank?
        Rails.logger.error("StoreDependenciesWorker: ConfigSet not found for config_set_id=#{meta[:config_set_id]}")
        return
      end

      compress_and_store_dump(config_set, @unique_file_string)
    end

    def process_record(record, meta)
      begin
        record.deep_symbolize_keys!
        setup_instance_variables(model_data: record[:model_data], sandbox_data: record[:sandbox_data], config_set_id: meta[:config_set_id],
                                 account_id: Account.current.id, service_id: meta[:service_id], flow_type: meta[:flow_type])

        # set workspace for the record
        workspace_id = record[:primary_data][:workspace_id] || Account.current.global_workspace_from_cache.display_id
        Rails.logger.info("===> Setting workspace_id=#{workspace_id} for record_data=#{record}")
        workspace = Account.current.workspaces.visible_include_global.find_by(display_id: workspace_id)
        return if workspace.blank?

        workspace.make_current
        resolve_markers_in_record(record)

        # parent_inst_config represents the instance configuration of the dependency record.
        @parent_inst_config = find_instance_config(record[:primary_data])

        if @parent_inst_config.blank?
          Rails.logger.error("Parent configuration not found for #{record[:primary_data]}")
        else
          if @parent_inst_config.event_time_ms.to_i <= record[:event_timestamp].to_i
            process_dependencies(record)
          else
            Rails.logger.info("Skipping instance config dependency population :: #{@parent_inst_config.event_time_ms.to_i} :: #{record[:event_timestamp]}")
          end

          process_clone_data if can_process_clone_data?
        end

      rescue => e
        Rails.logger.error("Store Dependencies worker :: Error while processing record :: #{record.inspect}")
        Rails.logger.error("Store Dependencies worker :: Error message :: #{e.message}")
        Rails.logger.error("Store Dependencies worker :: Error backtrace :: #{e.backtrace}")
      ensure
        Rails.logger.info("Store Dependencies worker :: Cloning activities running :: #{record.inspect}")
        post_clone_activities if clone?
      end
    end

    def resolve_markers_in_record(record)
      record_data = record.deep_dup
      marker_processor = InstanceManagement::Modules::Utils::MarkerProcessor.new
      marker_processor.update_marker_api_names([record_data])
      marker_processor.update_marker_target_value([record_data])
    end

    def process_dependencies(record)
      dependencies_list = build_dependencies_list(record)
      dependent_config_ids = fetch_dependencies_ids(dependencies_list)

      clean_up_old_dependencies(dependent_config_ids)
      return Rails.logger.error('Dependent configurations not present') if dependent_config_ids.blank?

      save_instance_config_mapping(dependent_config_ids)
    end

    def post_clone_activities
      incr_redis_processed_data_count(@account_id, @config_set_id, @service_id)
      update_redis_last_activity_time(@account_id, @config_set_id, @service_id, CLONE_TYPES[:CONFIGURATION_DATA])
      check_and_update_completion(@account_id, @config_set_id, @service_id)
    end

    def mark_config_set_items_completed_in_bulk
      return if @config_set_item_ids.blank?

      InstanceManagement::ConfigSetItem.where(id: @config_set_item_ids, account_id: @account_id)
                                       .update_all(status: InstanceManagement::ConfigSetItem.statuses[:completed])
      @config_set_item_ids.count
    end

    def fetch_dependencies_ids(dependencies)
      dependent_inst_config_ids = []
      dependencies.each do |dependency|
        next if dependency[:entity_type] == 'Workspace'

        dependent_configuration = instance_config_by_entity_id(dependency)
        dependent_configuration ||= populate_dependent_configuration(dependency)

        if dependent_configuration.blank?
          Rails.logger.error("Dependent config: Target record not found for #{dependency}")
          next
        end

        dependent_inst_config_ids << dependent_configuration.id
      end
      dependent_inst_config_ids
    end

    def instance_config_by_entity_id(dependency)
      find_by_hash = {
        module_type: dependency[:module_type],
        entity_type: dependency[:entity_type],
        entity_id: dependency[:entity_id]
      }
      find_by_hash[:workspace_api_name] = get_ws_api_name(dependency[:workspace_id])
      Account.current.instance_configurations.find_by(find_by_hash)
    end

    # Override handle_remote_service_module to add ComputeDependenciesWorker trigger
    def handle_remote_service_module(service_module, dependency)
      instance_config = super(service_module, dependency)
      return instance_config if instance_config.blank?

      # Trigger compute dependencies for specific module types
      InstanceManagement::ComputeDependenciesWorker.new.perform({ configuration_id: instance_config.id }) if MODULES_FOR_DEPENDENCY_CALCULATION[instance_config.module_type].present?
      instance_config
    end

    # ----------------------------------------------------------------
    # 2)   "clone flow" logic
    #    - Resolve markers inside @model_data
    #    - store resolved data in file S3
    # ----------------------------------------------------------------
    def process_clone_data
      #  find_or_create a config_set_item for the model (parent)
      parent_config_set_item = find_or_initialize_config_set_item(@parent_inst_config, @config_set_id)
      marker_processor = InstanceManagement::Modules::Utils::MarkerProcessor.new
      marker_processor.update_marker_api_names([@sandbox_payload])
      store_resolved_model_data(parent_config_set_item, @sandbox_payload)
    end

    def store_resolved_model_data(config_set_item, final_data)
      Rails.logger.info("Storing resolved clone data. config_set_item=#{config_set_item.id}, data=#{final_data}")
      store_module_data_local(config_set_item, final_data, true, @unique_file_string)
      @config_set_item_ids << config_set_item.id
    end

    def check_and_update_completion(account_id, config_set_id, service_id)
      total_message_count = get_total_data_published_count(account_id, config_set_id, service_id)
      processed_count = get_processed_data_count(account_id, config_set_id, service_id)
      return unless total_message_count > 0 && (processed_count == total_message_count)

      config_set = InstanceManagement::ConfigSet.find_by(id: config_set_id)
      if config_set.blank?
        Rails.logger.error("StoreDependenciesWorker: ConfigSet not found for config_set_id=#{config_set_id}")
        return
      end

      data = config_set.additional_data || {}
      ms_meta = data['microservices_meta'] || {}
      entry = ms_meta[service_id.to_s]

      # Only update if the microservice was sent the DATA EXPORTED HOOK
      return unless entry.present? && (entry['status'] == STATUS[:DATA_EXPORTED] || entry['status'] == STATUS[:DATA_EXPORT_STARTED])

      Rails.logger.info("StoreDependenciesWorker: Marking service_id=#{service_id} as 'DATA_EXPORT_PROCESSED' for ConfigSet #{config_set_id}")
      MicroserviceFlowService.update_microservice_status({ config_set: config_set, service_id: service_id, new_status: STATUS[:DATA_EXPORT_PROCESSED] })
    end
  end
end
