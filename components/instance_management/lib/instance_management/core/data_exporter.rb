# frozen_string_literal: true

module InstanceManagement
  module Core
    class DataExporter
      include InstanceManagement::Constants
      include InstanceManagement::Core::Helpers::StorageHelper
      include InstanceManagement::InstanceConfigurationHelper

      attr_reader :config_set_id

      def initialize(params)
        @config_set = params[:config_set] || InstanceManagement::ConfigSet.find_by(params[:config_set_id])
        @clone_flow = params[:clone_flow] || false
      end

      def perform
        begin
          return if @config_set.completed?

          export_global_configurations
          export_local_configurations
          # these below operations will be called from microservices hook in case of clone flow and remote modules is present
          if can_skip_storing_config_set_in_index?
            compress_and_store_dump(@config_set)
            Rails.logger.info('Flag is enabled so index dump will be pushed to S3 via microserviceflow service')
          else
            handle_post_export
          end
          Rails.logger.info("Successfully exported the config set #{@config_set.id}")
        rescue => ex
          Rails.logger.error("Failed to export the config set #{@config_set.id} - #{ex.message} - #{ex.backtrace.join('\n')}")
          @config_set.failed!
        end
        @config_set.status
      end

      private

      def can_skip_storing_config_set_in_index?
        Account.current.er_sandbox_sdk? && @clone_flow
      end

      def handle_post_export
        store_config_set_index(@config_set)
        compress_and_store_dump(@config_set)
        @config_set.update(status: InstanceManagement::ConfigSet.statuses[:import_initiated])
      end

      def export_global_configurations
        workspace = Account.current.global_workspace_from_cache.make_current
        Workspace.current.cleanup_skip_resolve_list
        export_configurations(workspace, filtered_global_module_order)
      end

      def export_local_configurations
        Account.current.workspaces_from_cache.each do |workspace|
          next if workspace.global_workspace?
          workspace.make_current
          Workspace.current.cleanup_skip_resolve_list
          export_configurations(workspace, filtered_local_module_order)
        end
      end

      def export_configurations(workspace, modules)
        available_modules = modules_for_export(@config_set, workspace)
        modules.each do |module_type, module_config_data|
          start_time = Time.zone.now
          next unless available_modules.include?(module_type)
          module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
          # we can ignore export for the remote models in clone , because export for those models will be pushed via SDK
          remote_module = Account.current.er_sandbox_sdk? && !!module_config_data[:remote]
          next if remote_module && @clone_flow && !module_config_data[:copy_only_referred]

          export_module(module_handler, workspace, module_type, remote_module)
          Rails.logger.info("Exported #{module_type} for workspace #{workspace.api_name} in #{Time.zone.now - start_time} seconds")
        end
      end

      def export_module(module_handler, workspace, module_type, remote_module)
        config_set_items = @config_set.config_set_items.where(module_type: module_type, workspace_api_name: workspace.api_name)
        config_set_items.find_in_batches(batch_size: 300) do |batch_items|
          remote_module ? export_remote_module(module_handler, batch_items) : export_local_module(module_handler, batch_items)
        end
      end

      def export_remote_module(module_handler, config_set_items)
        config_set_items.each_slice(REMOTE_MODULE_BATCH_SIZE) do |config_set_items_batch|
          export_module_data(module_handler, config_set_items_batch)
        end
      end

      def export_module_data(module_handler, config_set_items_batch)
        begin
          response = module_handler.export_batch(config_set_items_batch)
          if response[:code].eql?(200)
            process_exported_data(module_handler, config_set_items_batch, response[:body])
          else
            update_failed_items(config_set_items_batch, response[:body])
          end
        rescue => ex
          update_failed_items(config_set_items_batch, ex.message)
          Rails.logger.error("Export config set item failed #{config_set_items_batch.inspect} - #{ex.message} with #{ex.backtrace.join('\n')}")
        end
        config_set_items_batch
      end

      def process_exported_data(module_handler, config_set_items_batch, export_data_arr)
        module_handler.marker_processor.update_marker_api_names(export_data_arr)
        export_data_hash = export_data_arr.index_by { |model_hash| model_hash.dig(:model_data, :api_name) }
        config_set_items_batch.each do |config_set_item|
          begin
            export_data = export_data_hash[config_set_item.entity_api_name]
            if export_data.blank?
              config_set_item.update(status: :system_failed, export_exceptions: "Record not found")
              next
            end
            store_module_data_local(config_set_item, export_data, true)
            config_set_item.completed!
          rescue => ex
            error_msg = "Export config set item failed #{config_set_item.inspect} - #{ex.message} with #{ex.backtrace.join("\n")}"
            Rails.logger.error(error_msg)
            config_set_item.update(status: :system_failed, export_exceptions: error_msg)
          end
        end
        config_set_items_batch
      end

      def export_local_module(module_handler, batch_items)
        model_api_name_hash = module_handler.find_configs_by_api_names(batch_items.map(&:entity_api_name))
        batch_items.each do |item|
          export_local_item(module_handler, model_api_name_hash, item)
        end
      end

      def export_local_item(module_handler, model_api_name_hash, item)
        begin
          model = model_api_name_hash[item.entity_api_name]
          store_module_data_local(item, module_handler.export(model))
          item.completed!
        rescue => ex
          error_msg = "Export config set item failed #{item.inspect} - #{ex.message} with #{ex.backtrace.join('\n')}"
          Rails.logger.error(error_msg)
          item.update(status: :system_failed, export_exceptions: error_msg)
        end
        item
      end

      def update_failed_items(config_set_items, error_message)
        config_set_items.each { |config_set_item| config_set_item.update!(status: :system_failed, additional_data: error_message) }
      end

      def modules_for_export(config_set, workspace)
        config_set.config_set_items.where(workspace_api_name: workspace.api_name).distinct.pluck(:module_type)
      end
    end
  end
end
