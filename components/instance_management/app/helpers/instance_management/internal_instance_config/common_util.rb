# frozen_string_literal: true
module InstanceManagement
  module InternalInstanceConfig
    module CommonUtil
      CONFIG_SET_ITEM_BATCH_SIZE = 10

      def handle_config_set_items(valid_records, params)
        config_set_items = build_config_set_items(valid_records, params)
        bulk_save_config_set_items(config_set_items)
      end

      def create_config_set_item(config_set_id, instance_config)
        InstanceManagement::ConfigSetItem.create!(
          account_id: instance_config.account_id,
          workspace_api_name: instance_config.workspace_api_name,
          config_set_id: config_set_id,
          entity_id: instance_config.entity_id,
          entity_api_name: instance_config.entity_api_name,
          entity_type: instance_config.entity_type,
          module_type: instance_config.module_type,
          title: instance_config.title,
          status: InstanceManagement::ConfigSetItem.statuses[:not_processed]
        )
        instance_config
      end

      private

      ## -----------------------
      ## Bulk Insert config_set_items
      ## -----------------------
      def build_config_set_items(records, params)
        config_set_id = params[:config_set_id]

        # Build an array of attributes
        records.map do |record|
          {
            account_id:          record[:account_id],
            workspace_api_name:  record[:workspace_api_name],
            config_set_id:       config_set_id,
            entity_id:           record[:entity_id],
            entity_api_name:     record[:entity_api_name],
            entity_type:         record[:entity_type],
            module_type:         record[:module_type],
            title:               record[:title],
            status:              InstanceManagement::ConfigSetItem.statuses[:not_processed]
          }
        end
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

      def bulk_save_config_set_items(config_set_items)
        # For partial success, we typically do smaller slices. We do it in slices of N:
        config_set_items.each_slice(CONFIG_SET_ITEM_BATCH_SIZE) do |batch|
          InstanceManagement::ConfigSetItem.import(
            batch,
            on_duplicate_key_ignore: true
          )
        end
      end

      def build_instance_config_attributes(record, additional_meta)
        {
          account_id:  additional_meta[:account_id],
          entity_id:   record[:model_id],
          entity_type: additional_meta[:entity_type],
          module_type: additional_meta[:module_type],
          workspace_api_name: get_ws_api_name(record[:workspace_id]),
          entity_api_name:     record[:entity_api_name],
          title:               record[:title],
          visible:             record[:visible],
          required:            record[:required],
          parent_entity_api_name: record[:parent_entity_api_name],
          parent_module_type:     record[:parent_module_type],
          parent_ws_api_name:     get_workspace(record[:parent_ws_id])&.api_name,
          created_by: User.current.id,
          updated_by: User.current.id,
          event_time_ms: record[:event_timestamp]
        }
      end

      def pre_validate_records(records, additional_meta)
        valid_records = []
        errors = []

        records.each_with_index do |record, index|
          begin
            validate_instance_config_params(record, true, additional_meta)
            valid_records << build_instance_config_attributes(record, additional_meta)
          rescue StandardError => e
            errors << { index: index, record: record, error: e.message }
          end
        end
        [valid_records, errors]
      end

      def render_early_failure(records, errors)
        render json: {
          status: 'failed',
          total_records: records.size,
          successful_records: 0,
          failed_records: records.size,
          errors: errors
        }, status: :unprocessable_entity
      end

      def render_success(records, valid_records, errors)
        render json: {
          status: 'success',
          total_records: records.size,
          successful_records: valid_records.size,
          failed_records: errors.size,
          errors: errors
        }, status: :ok
      end
    end
  end
end
