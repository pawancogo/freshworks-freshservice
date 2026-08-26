# frozen_string_literal: true
module InstanceManagement
  module Core
    module Helpers
      module ConfigSetHelper
        include InstanceManagement::InternalInstanceConfig::Constants

        def create_csi_for_remote_dependency
          module_types = dependent_reference_module_types
          return if module_types.blank?

          initial_config_set_items = fetch_initial_config_set_items(module_types)
          return if initial_config_set_items.blank?

          existing_items_set = build_existing_items_set
          processing_queue = initialize_processing_queue(initial_config_set_items)

          total_created = process_dependency_queue(processing_queue, existing_items_set)

          Rails.logger.info("[ExportDataWorker] Completed dependency processing. Total config set items created: #{total_created}")
        end

        def dependent_reference_module_types
          DEPENDENT_REFERENCE_MODULES.keys.map(&:to_s)
        end

        def fetch_initial_config_set_items(module_types)
          config_set_items = @config_set.config_set_items.where(module_type: module_types)
          Rails.logger.info("[ExportDataWorker] Found #{config_set_items.count} initial config set items to process")
          config_set_items
        end

        def build_existing_items_set
          @config_set.config_set_items
                     .pluck(:workspace_api_name, :module_type, :entity_api_name)
                     .map { |ws, mt, ea| build_config_key(ws, mt, ea) }
                     .to_set
        end

        def initialize_processing_queue(config_set_items)
          grouped_items = group_config_set_items(config_set_items)
          configurations = bulk_fetch_configurations_by_groups(grouped_items)

          Rails.logger.info("[ExportDataWorker] Initialized queue with #{configurations.count} configurations")
          configurations
        end

        def group_config_set_items(config_set_items)
          config_set_items.group_by do |csi|
            [csi.workspace_api_name, csi.module_type]
          end
        end

        def bulk_fetch_configurations_by_groups(grouped_items)
          configurations = []

          grouped_items.each do |(workspace_api_name, module_type), items|
            entity_api_names = items.map(&:entity_api_name).uniq

            configs = @config_set.source_account.instance_configurations.where(
              workspace_api_name: workspace_api_name,
              module_type: module_type,
              entity_api_name: entity_api_names
            )

            configurations.concat(configs.to_a)
          end

          configurations
        end

        def process_dependency_queue(processing_queue, existing_items_set)
          processed_configs = Set.new
          total_created = 0

          while processing_queue.any?
            config = processing_queue.shift
            next if skip_processed_config?(config, processed_configs)

            processed_configs.add(build_config_key_from_config(config))

            created_count = process_single_configuration(config, processing_queue, existing_items_set)
            total_created += created_count
          end

          total_created
        end

        def skip_processed_config?(config, processed_configs)
          config_key = build_config_key_from_config(config)
          processed_configs.include?(config_key)
        end

        def process_single_configuration(config, processing_queue, existing_items_set)
          dependent_reference_types = get_dependent_reference_types(config)
          return 0 if dependent_reference_types.blank?

          dependent_references = fetch_dependent_references(config, dependent_reference_types)
          return 0 if dependent_references.blank?

          Rails.logger.info("[ExportDataWorker] Processing config #{config.entity_api_name}, found #{dependent_references.count} dependent references")

          dependent_config_set_items = process_dependent_references(
            dependent_references,
            processing_queue,
            existing_items_set
          )

          bulk_insert_config_set_items(dependent_config_set_items, config)
        end

        def get_dependent_reference_types(config)
          DEPENDENT_REFERENCE_MODULES[config.module_type.to_sym]
        end

        def fetch_dependent_references(config, dependent_reference_types)
          config.dependent_configurations
                .where(module_type: dependent_reference_types)
                .includes(:workspace)
        end

        def process_dependent_references(dependent_references, processing_queue, existing_items_set)
          dependent_config_set_items = []

          dependent_references.each do |dependent_config|
            item_key = build_config_key_from_config(dependent_config)
            next if existing_items_set.include?(item_key)

            existing_items_set.add(item_key)
            processing_queue << dependent_config

            dependent_config_set_items << build_config_set_item_attributes(dependent_config)
          end

          dependent_config_set_items
        end

        def build_config_set_item_attributes(dependent_config)
          {
            account_id: dependent_config.account_id,
            workspace_api_name: dependent_config.workspace_api_name,
            config_set_id: @config_set.id,
            entity_id: dependent_config.entity_id,
            entity_api_name: dependent_config.entity_api_name,
            entity_type: dependent_config.entity_type,
            module_type: dependent_config.module_type,
            title: dependent_config.title,
            status: InstanceManagement::ConfigSetItem.statuses[:not_processed]
          }
        end

        def bulk_insert_config_set_items(dependent_config_set_items, config)
          return 0 if dependent_config_set_items.blank?

          Rails.logger.info("[ExportDataWorker] Creating #{dependent_config_set_items.count} config set items for #{config.entity_api_name}")
          InstanceManagement::ConfigSetItem.insert_all(dependent_config_set_items)
          dependent_config_set_items.count
        end

        def build_config_key(workspace_api_name, module_type, entity_api_name)
          "#{workspace_api_name}|#{module_type}|#{entity_api_name}"
        end

        def build_config_key_from_config(config)
          build_config_key(config.workspace_api_name, config.module_type, config.entity_api_name)
        end
      end
    end
  end
end
