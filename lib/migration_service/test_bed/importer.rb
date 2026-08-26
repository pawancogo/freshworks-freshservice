# frozen_string_literal: true

module MigrationService
  module TestBed
    class Importer < InstanceManagement::Core::DataImporter
      def import_config_set_from_index
        config_set = InstanceManagement::ConfigSet.find_or_initialize_by(linked_config_set_id: export_config_set_id)
        def config_set.validate_cloned_instance
        end

        if config_set.new_record?
          config_set.assign_attributes(
          name: config_set_name,
          description: config_set_description,
          operation_type: :import_set,
          operation_context: operation_context,
          workspace_id: @workspace.display_id,
          source_instance_id: -1,
          target_instance_id: target_instance.id,
          source_account_id: source_account_id,
          target_account_id: target_account_id,
          target_workspace_id: target_workspace_id
          )
          config_set.save!
        end
        return config_set if config_set.initiated?

        find_each_items_from_index_csv("#{config_set_path}/index.csv") do |item_hash_batch|
          config_set_items = []
          item_hash_batch.each do |item_hash|
            config_set_items << InstanceManagement::ConfigSetItem.new(
            config_set_id: config_set.id,
            workspace_api_name: item_hash[:workspace_api_name],
            module_type: item_hash[:module_type],
            entity_api_name: item_hash[:entity_api_name],
            title: item_hash[:title],
            entity_type: item_hash[:entity_type],
            status: InstanceManagement::ConfigSetItem.statuses[:not_processed]
            )
          end
          config_set.bulk_save_items(config_set_items)
        end

        config_set.initiated!
        config_set
      end
    end
  end
end
