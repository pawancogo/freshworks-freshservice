# frozen_string_literal: true

module InstanceManagement
  module Modules
    class RemoteModuleConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::InstanceConfigurationHelper

      attr_accessor :instance_service_module_mapping, :instance_service, :marker_processor, :last_retry

      def initialize(module_type)
        @instance_service_module_mapping = find_instance_service_module_mapping(module_type)
        @instance_service = instance_service_module_mapping.instance_service
        @marker_processor = InstanceManagement::Modules::Utils::MarkerProcessor.new
      end

      def export_batch(config_set_items_batch)
        instance_service.export(build_export_params(config_set_items_batch))
      end

      def import_batch(config_set_items_batch, import_data_arr)
        self.unresoved_dependencies = {}
        processed_data = process_import_data(import_data_arr)
        import_params = build_import_params(processed_data)
        Rails.logger.info("import_data_arr:: #{import_data_arr}")
        Rails.logger.info("import_params:: #{import_params}")
        response = instance_service.import(import_params)
        import_response = handle_import_response(response[:code], response[:body], config_set_items_batch)
        { import_response: import_response, unresolved_dependencies: unresoved_dependencies }
      end

      def resolve_api_name(namespace, source_by, source_value, field_name)
        instance_service.resolve_field_to_value(namespace, { source_by: source_by, source_value: source_value, field_name: field_name })
      end

      def internal_url(config)
        workspace_id = fetch_workspace_id(config.workspace_api_name)
        workspace = InstanceManagement::Utils.ws_by_api_name(config.workspace_api_name)
        entity_id = resolve_from_configuration(workspace, config.module_type, config.entity_api_name)&.entity_id
        return '' if entity_id.blank?

        instance_config = find_instance_service_module_mapping(config.module_type)
        return '' if instance_config.blank?

        url = instance_config.module_config_data['url']
        return '' if url.blank?

        parent_entity_id = (InstanceManagement::InstanceConfiguration.find_by(entity_api_name: config.entity_api_name, workspace_api_name: config.workspace_api_name, module_type: config.module_type)&.parent&.entity_id if url.include?("{parent_entity_id}"))

        url % { workspace_id: workspace_id, entity_id: entity_id, parent_entity_id: parent_entity_id }
      end

      def find_child_config_by_api_name(child_module_type, api_name, workspace = Workspace.current)
        InstanceManagement::InstanceConfiguration.find_by(module_type: child_module_type, entity_api_name: api_name, workspace_api_name: workspace.api_name)&.entity_id
      end

      private

      def find_instance_service_module_mapping(module_type)
        InstanceServiceModuleMapping.active_remote_modules.find_by(module_config_name: module_type)
      end

      def process_import_data(import_data_arr)
        marker_processor.update_marker_target_value(import_data_arr)
        self.unresoved_dependencies = marker_processor.unresolved_markers
        marker_processor.unresolved_markers = {}
        import_data_arr
      end

      def handle_import_response(response_code, response_data, config_set_items_batch)
        import_response_map = build_import_response_map(response_code, response_data)
        mark_unprocessed_items_as_failed(import_response_map, config_set_items_batch)
        import_response_map
      end

      def build_import_response_map(response_code, response_data)
        return {} unless response_code.eql?(200)

        response_data.each_with_object({}) do |response_item, map|
          map[response_item["api_name"]] = response_item.deep_symbolize_keys
        end
      end

      def mark_unprocessed_items_as_failed(import_response_map, config_set_items)
        unprocessed_api_names = config_set_items.map(&:entity_api_name) - import_response_map.keys
        unprocessed_api_names.each do |api_name|
          import_response_map[api_name] = {
                                            status: InstanceManagement::ConfigSetItem.statuses[:system_failed]
                                          }
        end
      end

      def model_config_params
        { model_namespace: instance_service_module_mapping.module_name, model_config: instance_service_module_mapping.module_config_name }
      end

      def build_export_params(config_set_items_batch)
        model_config_params.merge(find_by: 'api_name', records: config_set_items_batch.map(&:entity_api_name))
      end

      def build_import_params(import_data)
        model_config_params.merge(records: import_data, last_retry: last_retry, operation_context: operation_context)
      end
    end
  end
end
