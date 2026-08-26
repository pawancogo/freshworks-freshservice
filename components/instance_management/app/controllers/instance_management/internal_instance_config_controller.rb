# frozen_string_literal: true
module InstanceManagement
  class InternalInstanceConfigController < InstanceManagement::InternalBaseController
    include InstanceManagementClient::ConfigurationUtil
    include InstanceManagementClient::RedisUtil
    include InstanceManagement::Constants
    include InstanceManagement::InternalInstanceConfig::Constants
    include InstanceManagement::InternalInstanceConfig::CommonUtil
    include InstanceManagement::InternalInstanceConfig::ValidationUtil

    before_action :validate_instance_config_params, only: %i(instance_config)
    before_action :validate_flow_type, only: %i(instance_config instance_config_dependency bulk_instance_config bulk_instance_config_dependency)
    before_action :validate_ic_dependency_params, only: %i(instance_config_dependency)
    before_action :validate_permission, except: %i(export_complete)
    before_action :validate_bulk_request, only: %i(bulk_instance_config bulk_instance_config_dependency)
    before_action :load_config_set, :validate_clone_type, only: %i(export_complete)

    # instance_config API is used to populate/destroy instance configuration which is triggered from sandbox SDK
    def instance_config
      service_module_mapping = find_service_module_mapping(params[:model_namespace], params[:model_config])
      return unless service_module_mapping

      render json: { status: true, instance_configuration: process_instance_config.to_json }
    rescue => e
      Rails.logger.error("[Error] Transaction: instance_config :: Error: #{e.message} :: #{e.backtrace}")
      render_json_with_log("Error while #{params[:request_action_type]} instance configuration", 400)
    end

    # instance_config_dependency API is used to populate instance configuration dependency which is triggered from sandbox SDK
    def instance_config_dependency
      sanitized_params = params.except(:internal_instance_config, :controller, :action).permit!
      service_module_mapping = find_service_module_mapping(sanitized_params.dig(:primary_data, :model_namespace), sanitized_params.dig(:primary_data, :model_config))
      return unless service_module_mapping
      additional_meta = build_additional_meta(params)
      SidekiqWorker.enqueue(InstanceManagement::StoreDependenciesWorker, { account_id: additional_meta[:account_id], records: [sanitized_params.to_h.deep_stringify_keys], additional_meta: additional_meta })
      render json: { status: true, message: 'Job enqueued to store dependencies' }
    end

    def bulk_instance_config
      service_module_mapping = find_service_module_mapping(params[:model_namespace], params[:model_config])
      return unless service_module_mapping
      records = params[:records] || []

      # 1) Pre-validate records and build attribute hashes
      additional_meta = build_additional_meta(params)
      valid_records, errors = pre_validate_records(records, additional_meta)

      # Handle case where no records are valid
      return render_early_failure(records, errors) if valid_records.blank?

      # 2) Bulk Upsert InstanceConfigurations
      begin
        bulk_upsert_instance_config(valid_records)
      rescue StandardError => e
        errors << { error: "Bulk import failed: #{e.message}" }
        return render_early_failure(records, errors)
      end

      # 3) Create ConfigSetItems if needed (for 'clone' flow)
      handle_config_set_items(valid_records, params) if service_module_mapping.module_config_data['copy_only_referred'].blank?

      # 4) Update Redis activity time if conditions are met
      update_redis_if_needed(params.deep_symbolize_keys, CLONE_TYPES[:CONFIGURATION_META])

      # 5) Render success response
      render_success(records, valid_records, errors)
    end

    def bulk_instance_config_dependency
      service_module_mapping = find_service_module_mapping(params[:model_namespace], params[:model_config])
      return unless service_module_mapping

      additional_meta = build_additional_meta(params)
      success_records, error_indexes = process_records(params[:records])

      SidekiqWorker.enqueue(InstanceManagement::StoreDependenciesWorker, { account_id: additional_meta[:account_id], records: success_records, additional_meta: additional_meta })

      response = build_response(success_records, error_indexes)
      update_redis_if_needed(params.deep_symbolize_keys, CLONE_TYPES[:CONFIGURATION_DATA])

      render json: response[:body], status: response[:status]
    end

    # POST /internal_instance_config/export_complete
    def export_complete
      account_id = params[:account_id].to_i
      config_set_id = params[:config_set_id]
      service_id = Thread.current[:instance_service_id].to_i
      clone_type = params[:clone_type].to_s

      if clone_type.eql?(CLONE_TYPES[:CONFIGURATION_DATA])
        total_data_published = params[:total_data_published]
        update_redis_total_data_count(account_id, config_set_id, service_id, total_data_published)
      end

      error_message = params[:error].to_s
      config_set = @config_set

      # Determine the status based on presence of an error message
      status = fetch_export_complete_status(clone_type, account_id, config_set_id, service_id, error_message)

      begin
        MicroserviceFlowService.update_microservice_status({
          config_set: config_set,
          service_id: service_id,
          new_status: status,
          error_message: error_message
        })

        render json: { message: 'Export complete hook received' }, status: :ok
      rescue => e
        handle_export_complete_error(e)
      end
    end

    private

    def fetch_export_complete_status(clone_type, account_id, config_set_id, service_id, error_message)
      return STATUS[:FAILED] if error_message.present?

      case clone_type
      when CLONE_TYPES[:CONFIGURATION_META]
        STATUS[:CONFIGURATION_SYNCED]
      when CLONE_TYPES[:CONFIGURATION_DATA]
        total_message_count = get_total_data_published_count(account_id, config_set_id, service_id)
        processed_count = get_processed_data_count(account_id, config_set_id, service_id)
        if total_message_count == processed_count
          STATUS[:DATA_EXPORT_PROCESSED]
        else
          STATUS[:DATA_EXPORTED]
        end
      end
    end

    def process_records(records)
      success_records = []
      error_indexes = []

      records.each_with_index do |record, index|
        begin
          validate_ic_dependency_params(record.to_h, true)
          success_records << record.to_h
        rescue => e
          error_indexes << { record_index: index, error: e.message }
        end
      end

      [success_records, error_indexes]
    end

    def build_response(success_records, error_indexes)
      results = { record_indexes: (0...success_records.size).to_a, message: 'Job enqueued to store dependencies' }

      if error_indexes.present?
        { body: { status: 'failed', errors: error_indexes, processing_records: results }, status: :unprocessable_entity }
      else
        { body: { status: 'success', processing_records: results }, status: :ok }
      end
    end

    def find_service_module_mapping(module_name, module_config)
      service_module_mapping = InstanceServiceModuleMapping.remote_modules.find_by(module_name: module_name, module_config_name: module_config)
      unless service_module_mapping
        render_json_with_log('Service module mapping not found', 404)
        return nil
      end
      if %i[inactive error].include?(service_module_mapping.status.to_sym)
        render_json_with_log('Service module mapping is not active', 400)
        return nil
      end
      service_module_mapping
    end

    def process_instance_config(config_params = params)
      destroy_action_type(config_params) ? destroy_instance_configuration(config_params) : save_instance_configuration(config_params)
    end

    def destroy_action_type(config_params)
      config_params[:request_action_type] == DESTROY_ACTION_TYPE
    end

    def load_config_set
      # Find the config set based on the provided config_set_id
      @config_set = InstanceManagement::ConfigSet.find_by(id: params[:config_set_id])
      return if @config_set.present?

      render_json_with_log('Config set not present', 404)
    end

    def update_redis_if_needed(params, clone_type)
      service_id = Thread.current[:instance_service_id]
      return unless clone_flow?(params[:flow_type]) && params[:config_set_id].present? && service_id.present?

      update_redis_last_activity_time(params[:account_id], params[:config_set_id], service_id, clone_type)
    end

    def handle_export_complete_error(exception)
      Rails.logger.error("[InternalInstanceConfigController] Failed to process export_complete :: #{exception.backtrace&.join("\n")}")
      render_json_with_log("Failed to process callback: #{exception.message}", 400)
    end

    def build_additional_meta(params)
      {
        account_id: params[:account_id],
        user_id: params[:user_id],
        # workspace_id: params[:workspace_id],
        entity_type: params[:model_namespace],
        module_type: params[:model_config],
        flow_type: params[:flow_type],
        config_set_id: params[:config_set_id],
        service_id: Thread.current[:instance_service_id]
      }
    end
  end
end
