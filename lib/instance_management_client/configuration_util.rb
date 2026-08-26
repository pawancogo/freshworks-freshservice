# frozen_string_literal: true
module InstanceManagementClient
  module ConfigurationUtil
    # save_instance_configuration method is used to save the instance configuration for the given params.
    # It will create a new instance configuration if not present else update the existing instance configuration.
    # It will raise an error if instance configuration is not saved successfully.
    def save_instance_configuration(params_data)
      instance_config = Account.current.instance_configurations.find_or_initialize_by(imc_params_with_entity_api_name(params_data))
      if instance_config.event_time_ms.to_i > params_data[:event_timestamp].to_i
        Rails.logger.info('Skipping instance config save as the event is older')
        return instance_config
      end

      config_params = configuration_params(params_data)
      instance_config.assign_attributes(config_params)
      instance_config.created_by = User.current&.id if instance_config.new_record?
      instance_config.updated_at = Time.zone.now.utc
      instance_config.save!
      instance_config
    rescue => e
      Rails.logger.info("[Error] Transaction: save_instance_configuration :: Error: #{e.message} :: #{e.backtrace&.join("\n")}")
      raise('Error while saving instance configuration')
    end

    # destroy_instance_configuration method is used to destroy the instance configuration for the given params.
    # Associated instance configuration dependencies will also be deleted on destroying instance configuration.
    # It will raise an error if instance configuration is not present for the given params.
    def destroy_instance_configuration(params)
      instance_config = find_instance_config(params)
      return {} if instance_config.blank?

      instance_config.destroy!
    end

    ## Bulk Upsert
    def bulk_upsert_instance_config(valid_records)
      # on_duplicate_key_update => list of columns to update if a record already exists
      # The return value of import can be a BulkInsertResult or similar.
      result = InstanceManagement::InstanceConfiguration.import(valid_records, on_duplicate_key_ignore: true)
      return if valid_records.size == result.num_inserts

      Rails.logger.info "Total records inserted: #{result.num_inserts}"
      Rails.logger.info "Total failed records: #{valid_records.size - result.num_inserts}"
    end

    private

    def imc_params_with_entity_api_name(params_data)
      {
        account_id: params_data[:account_id],
        entity_type: params_data[:model_namespace],
        module_type: params_data[:model_config],
        entity_api_name: params_data[:entity_api_name],
        workspace_api_name: get_ws_api_name(params_data[:workspace_id])
      }
    end

    def imc_params_with_entity_id(params_data)
      {
        account_id: params_data[:account_id],
        entity_type: params_data[:model_namespace],
        module_type: params_data[:model_config],
        entity_id: params_data[:model_id],
        workspace_api_name: get_ws_api_name(params_data[:workspace_id])
      }
    end

    def get_ws_api_name(ws_id)
      workspace = get_workspace(ws_id)
      workspace ||= Account.current.global_workspace_from_cache
      workspace.api_name
    end

    def get_workspace(ws_id)
      return if ws_id.blank?

      Account.current.all_ws_from_cache_by_display_id[ws_id.to_i]
    end

    def configuration_params(params_data)
      config_params = params_data.slice(:entity_api_name, :title, :visible, :required, :parent_entity_api_name, :parent_module_type)
      config_params[:entity_id] = params_data[:model_id]
      config_params[:parent_ws_api_name] = get_workspace(params_data[:parent_ws_id])&.api_name
      config_params[:updated_by] = User.current&.id
      config_params[:event_time_ms] = params_data[:event_timestamp]
      config_params.as_json
    end

    def find_instance_config(params_data)
      im_config_params = imc_params_with_entity_id(params_data)
      Account.current.instance_configurations.find_by(im_config_params.as_json)
    end
  end
end
