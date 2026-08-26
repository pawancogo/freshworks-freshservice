# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Utils
      class MarkerProcessor
        attr_accessor :unresolved_markers
        attr_reader :marker_id_object_map, :marker_field_id_map, :module_service_map

        def initialize
          @marker_id_object_map = {} # marker_id => marker
          @marker_field_id_map = Hash.new { |hash, key| hash[key] = [] } # field_name => [marker_id]
          @module_service_map = {} # model_config => service
          @unresolved_markers = {} # module_api_name => [{workspace_api_name, module_type, api_name}]
        end

        # Adds target_value, replaced_count and marker_resolved fields to markers in the given module data hash
        # @param module_data_hash [Hash] The hash containing module data as value and module_api_name as key
        # @return updated_module_hash
        # sample input: [{"sandbox_data" => {"api_markers" => [{"entity_id" => 1, "entity_api_name" => "Ticket", "api_name" => "ticket_status", "source_value" => "Open", "model_namespace" => "Ticket", "model_config" => "TicketStatus", "workspace_id" => 1, "workspace_api_name" => "global", "marker_type" => 0, "field_names" => ["status"]}]}}]
        def update_marker_target_value(module_data_arr)
          process_markers(module_data_arr, :entity_api_name, :entity_id, :api_name, :target_value, ->(marker) { marker[:field_names] })
        end

        # Add api_name field in markers in the given module data hash
        # @param module_data_hash [Hash] The hash containing module data as value and module_api_name as key
        # @return module_data_hash
        # sample input: [{"sandbox_data" => {"api_markers" => [{"entity_id" => 1, "entity_api_name" => "Ticket", "api_name" => "ticket_status", "source_value" => "Open", "model_namespace" => "Ticket", "model_config" => "TicketStatus", "workspace_id" => 1, "workspace_api_name" => "global", "marker_type" => 0, "field_names" => ["status"]}]}}]
        def update_marker_api_names(module_data_arr)
          process_markers(module_data_arr, :entity_id, :entity_api_name, :source_value, :api_name)
        end

        private

        # Processes markers in the given module data hash
        # @param module_data_hash [Hash] The hash containing module data as value and module_api_name as key
        # @param key_field [Symbol] instance_configuration field to be used as key for field_value_map
        # @param value_field [Symbol] instance_configuration field to be used as value for field_value_map
        # @param marker_key_field [Symbol] marker field to be used for instance_configuration query and marker processing
        # @param value_key [Symbol] marker field to be created / updated after processing
        # @param marker_field_extractor [Proc, nil] The optional proc to extract marker fields
        # @return module_data_hash
        def process_markers(module_data_arr, key_field, value_field, marker_key_field, value_key, marker_field_extractor = nil)
          Rails.logger.tagged('MARKER-PROCESSOR') { Rails.logger.info("Processing markers for :: #{module_data_arr.size}") }
          log_marker_processing(module_data_arr)
          Rails.logger.tagged('MARKER-PROCESSOR') { Rails.logger.info("Processing markers args :: #{key_field} :: #{value_field} :: #{marker_key_field} :: #{value_key}") }

          field_value_map = build_field_value_map(module_data_arr, key_field, value_field, marker_key_field)

          module_data_arr.each do |module_data|
            marker_fields = extract_api_markers(module_data).map do |marker|
              next unless marker[:marker_type].zero?

              process_single_marker(marker, field_value_map, value_key, marker_key_field, module_data[:model_data][:api_name])
              marker_field_extractor&.call(marker)
            end.flatten.uniq.compact

            update_module_data(module_data, marker_fields) if marker_field_extractor
          end
          Rails.logger.tagged('MARKER-PROCESSOR') { Rails.logger.info("Post Processing markers for :: #{module_data_arr.size}") }
          log_marker_processing(module_data_arr)
        end

        # Processes a single marker
        # @param marker [Hash] The marker to process
        # @param field_value_map [Hash] field_value_map to be used for resolving field value
        # @param value_key [Symbol] instance_configuration field to be used as value for field_value_map
        # @param marker_key_field [Symbol] marker field to be used for instance_configuration query and marker processing
        # @param module_api_name [String] module_api_name to be used for logging unresolved markers
        # @return [void]
        def process_single_marker(marker, field_value_map, value_key, marker_key_field, module_api_name)
          key = generate_marker_key(marker[marker_key_field], marker[:model_namespace], marker[:model_config], marker[:workspace_api_name])
          marker[value_key] = resolve_field_value(field_value_map, key, marker, value_key)
          case value_key
          when :target_value
            handle_target_value(marker, module_api_name)
          when :api_name
            marker[:stale] = true unless marker[value_key]
          end
        end

        # Updates the target value for the given marker and logs an unresolved marker if the target value is not found
        # @param marker [Hash] The marker to update the target value for
        # @param module_api_name [String] The parent module API name
        # @return [void]
        def handle_target_value(marker, module_api_name)
          log_unresolved_marker(marker, module_api_name) unless marker[:target_value]
          marker[:marker_resolved] = !!marker[:target_value]
          marker_id_object_map[marker[:marker_id]] = marker
          update_marker_field_id_map(marker[:field_names], marker[:marker_id])
        end

        # Updates the marker field ID map with the given field names and marker ID
        # @param field_names [Array<String>] field names where marker is present
        # @param marker_id [String] The marker ID to update the map with
        # @return [void]
        def update_marker_field_id_map(field_names, marker_id)
          field_names.each { |field| marker_field_id_map[field] << marker_id }
          marker_field_id_map.transform_values!(&:uniq)
        end

        # Builds a map of field values from the given module data array
        # @param module_data_arr [Array<Hash>] The array of module data to build the map from
        # @param key_field [Symbol] instance_configuration field to be used as key
        # @param value_field [Symbol] instance_configuration field to be used as value
        # @param marker_key_field [Symbol] marker field to be used for instance_configuration query and marker processing
        # @return [Hash] The map of field values
        # sample output: {"1|Ticket|TicketStatus|global" => "Open"} or {"Open|Ticket|TicketStatus|global" => 1}
        def build_field_value_map(module_data_arr, key_field, value_field, marker_key_field)
          query_params = extract_query_attributes(module_data_arr, key_field, marker_key_field)
          Rails.logger.tagged('MARKER-PROCESSOR') { Rails.logger.info("query_params :: #{query_params}") }
          InstanceManagement::InstanceConfiguration.where(query_params).find_each(batch_size: 300).with_object({}) do |config, map|
            key = generate_marker_key(config.send(key_field), config.entity_type, config.module_type, config.workspace_api_name)
            map[key] = config.send(value_field)
          end
        end

        # Extracts query attributes from the given module data array
        # @param module_data_arr [Array<Hash>] The array of module data
        # @param key_field [Symbol] instance_configuration field to be used as key
        # @param marker_key_field [Symbol] marker field to be used for instance_configuration query and marker processing
        # @return [Hash] The extracted query attributes
        # sample output: {:entity_id => [1], :entity_type => ["Ticket"], :module_type => ["TicketStatus"], :workspace_api_name => ["global"]}
        def extract_query_attributes(module_data_arr, key_field, marker_key_field)
          attributes = Hash.new { |hash, key| hash[key] = [] }

          module_data_arr.each do |module_data|
            module_data.deep_symbolize_keys!
            extract_api_markers(module_data).each do |marker|
              next if !marker[:marker_type].zero? || marker[:stale]

              marker[:workspace_id] ||= Account.current.global_workspace_from_cache.display_id
              marker[:workspace_api_name] ||= workspace_id_api_name_map[marker[:workspace_id]]
              if marker[marker_key_field]
                attributes[key_field] << marker[marker_key_field]
                attributes[:entity_type] << marker[:model_namespace]
                attributes[:module_type] << marker[:model_config]
                attributes[:workspace_api_name] << marker[:workspace_api_name]
              end
            end
          end

          attributes.transform_values(&:uniq)
        end

        # Resolves the field value for the given marker, if present in map it returns value else fetches the value from service
        # @param field_value_map [Hash] field_value_map to be used for resolving field value
        # @param key [String] The key to use for resolving the field value
        # @param marker [Hash] The marker data to identify and hit the service to resolve the field value
        # @return [Object, nil] The resolved field value or nil if not found
        def resolve_field_value(field_value_map, key, marker, value_key)
          # Return cached value if present
          return field_value_map[key] if field_value_map.key?(key)

          resolved_value = compute_field_value(marker, value_key)
          cache_and_log_result(field_value_map, key, marker, value_key, resolved_value)
        end

        # Computes the field value based on marker state and service availability
        # @param marker [Hash] The marker data
        # @param value_key [Symbol] The value key to resolve
        # @return [Object] The resolved field value
        def compute_field_value(marker, value_key)
          return nil if marker[:stale]

          instance_service = fetch_service_for_marker(marker)
          return nil if instance_service.blank?

          resolve_value_through_service(instance_service, marker, value_key)
        end

        # Resolves value through the appropriate service (remote or local)
        # @param instance_service [Object] The service instance
        # @param marker [Hash] The marker data
        # @param value_key [Symbol] The value key to resolve
        # @return [Object] The resolved value
        def resolve_value_through_service(instance_service, marker, value_key)
          if instance_service.is_remote?
            resolve_remote_field_value(instance_service, marker, value_key)
          elsif formserv_model?(marker[:model_namespace])
            # Model namespaces that are managed by formserv should use formserv API instead of direct ActiveRecord queries
            fetch_formserv_module_field_value(marker, value_key)
          else
            fetch_local_field_value(marker, value_key)
          end
        end

        # Resolves field value through remote service
        # @param instance_service [Object] The remote service instance
        # @param marker [Hash] The marker data
        # @param value_key [Symbol] The value key to resolve
        # @return [Object] The resolved value from remote service
        def resolve_remote_field_value(instance_service, marker, value_key)
          field_args = fetch_field_args(marker, value_key)
          log_field_resolution(field_args: field_args)
          instance_service.resolve_field_to_value(marker[:model_namespace], field_args)
        end

        # Caches the resolved value and logs the resolution process
        # @param field_value_map [Hash] The cache map
        # @param key [String] The cache key
        # @param marker [Hash] The marker data
        # @param value_key [Symbol] The value key
        # @param resolved_value [Object] The resolved value
        # @return [Object] The resolved value
        def cache_and_log_result(field_value_map, key, marker, value_key, resolved_value)
          field_value_map[key] = resolved_value
          log_field_resolution(
            key: key,
            marker: marker,
            value_key: value_key,
            resolved_value: resolved_value
          )
          resolved_value
        end

        # Centralized logging for field resolution
        # @param params [Hash] The parameters to log
        # @return [void]
        def log_field_resolution(**params)
          return unless params.any?

          Rails.logger.tagged('MARKER-PROCESSOR') { Rails.logger.info("field_args :: #{params[:field_args]}") } if params[:field_args]

          return unless params[:key] && params[:marker] && params[:value_key] && params.key?(:resolved_value)
          Rails.logger.tagged('MARKER-PROCESSOR') do
            Rails.logger.info("resolve_field_value :: #{params[:key]} :: #{params[:marker]} :: #{params[:value_key]} :: #{params[:resolved_value]}")
          end
        end

        def fetch_local_field_value(marker, value_key)
          model = marker[:model_namespace].constantize
          entities =
            if value_key == :target_value
              result = model.where(api_name: marker[:api_name])
              result = result.where(marker[:filter_conditions]) if marker[:filter_conditions].present? && marker[:model_namespace] == 'Itil::Status'
              result
            else
              model.where(id: marker[:source_value])
            end

          return nil if entities.blank?

          entity_data = entities.first
          (value_key == :target_value) ? entity_data.try(:id) : entity_data.try(:api_name)
        end

        def fetch_formserv_module_field_value(marker, value_key)
          field_config = formserv_field_configuration(marker, value_key)

          entity = InstanceManagement::Modules::Utils::FormservFieldProcessor.new(
            filter_conditions: marker[:filter_conditions] || {},
            field_key: field_config[:field_key],
            field_value: field_config[:field_value],
            model_namespace: marker[:model_namespace]
          ).execute

          entity&.public_send(field_config[:result_method])
        end

        private

        def formserv_field_configuration(marker, value_key)
          if value_key == :target_value
            {
              field_key: :api_name,
              field_value: marker[:api_name],
              result_method: :id
            }
          else
            {
              field_key: :id,
              field_value: marker[:source_value],
              result_method: :api_name
            }
          end
        end

        def formserv_model?(model_namespace)
          ::InstanceManagement::Constants::FORMSERV_MODELS.include?(model_namespace)
        end

        def fetch_field_args(marker, value_key)
          if value_key == :target_value
            { source_by: :api_name, source_value: marker[:api_name], field_name: :id }
          else
            { source_by: :id, source_value: marker[:source_value], field_name: :api_name }
          end
        end

        # Updates the module data with the given marker fields
        # @param module_data [Hash] The module data to update
        # @param marker_fields [Array<String>] The marker fields to update
        # @return [void]
        def update_module_data(module_data, marker_fields)
          marker_field_id_map.slice(*marker_fields).each do |field_id, marker_ids|
            marker_ids.each do |marker_id|
              marker = marker_id_object_map[marker_id]
              module_data[:model_data][field_id.to_sym] = replace_markers(module_data[:model_data][field_id.to_sym], marker_id, marker)
            end
          end
        end

        # Fetches the service for the given marker
        # @param marker [Hash] The marker to fetch the service for
        # @return [Object, nil] The fetched service or nil if not found
        def fetch_service_for_marker(marker)
          module_service_map[marker[:model_config]] ||= begin
                                                          InstanceServiceModuleMapping.live_modules.find_by(module_config_name: marker[:model_config])&.instance_service
                                                        end
        end

        # Logs an unresolved marker
        # @param marker [Hash] The marker to log
        # @param module_api_name [String] The module API name parent api name of the unresolved marker
        # @return [void]
        def log_unresolved_marker(marker, module_api_name)
          Rails.logger.info "Unresolved Marker: #{marker.inspect}"
          unresolved_markers[module_api_name] ||= []
          unresolved_markers[module_api_name] << {
            workspace_api_name: (Workspace.current || Account.current.global_workspace_from_cache).api_name,
            module_type: marker[:model_config],
            api_name: marker[:api_name]
          }
        end

        # Replaces markers in the given data
        # @param data [Object] The data to replace markers in
        # @param marker_id [String] The marker ID to replace
        # @param marker [Hash] The marker to replace
        # @return [Object] The data with markers replaced
        def replace_markers(data, marker_id, marker)
          case data
          when String then replace_marker_in_string(data, marker_id, marker)
          when Array then data.map { |item| replace_markers(item, marker_id, marker) }
          when Hash then replace_markers_in_hash(data, marker_id, marker)
          else data
          end
        end

        # Replaces markers in the given hash
        # @param data [Hash] The hash to replace markers in
        # @param marker_id [String] The marker ID to replace
        # @param marker [Hash] The marker to replace
        # @return [Hash] The hash with markers replaced
        def replace_markers_in_hash(data, marker_id, marker)
          data.transform_keys { |key| replace_markers(key.to_s, marker_id, marker).to_s.to_sym }
              .transform_values { |value| replace_markers(value, marker_id, marker) }
        end

        # Replaces a marker in the given string
        # @param value [String] The string to replace the marker in
        # @param marker_id [String] The marker ID to replace
        # @param marker [Hash] The marker to replace
        # @return [String, Integer, nil] The string with the marker replaced, or the target value if the string matches the placeholder, or nil if the target value is not found
        def replace_marker_in_string(value, marker_id, marker)
          placeholder = "api_marker://#{marker_id}"

          raw_value = marker[:target_value]

          target_value =
            if raw_value.nil?
              nil
            elsif raw_value.is_a?(String) && raw_value.match?(/^\d+$/)
              raw_value.to_i
            else
              raw_value
            end

          return target_value.tap { increment_replaced_count(marker) } if value == placeholder

          if value.include?(placeholder)
            occurrences = value.scan(placeholder).size
            increment_replaced_count(marker, occurrences)
            value.gsub(placeholder, target_value.to_s)
          else
            value
          end
        end

        # Increments the replaced count for the given marker
        # @param marker [Hash] The marker to increment the replaced count for
        # @param count [Integer] The count to increment by (default: 1)
        # @return [void]
        def increment_replaced_count(marker, count = 1)
          marker[:replaced_count] = (marker[:replaced_count] || 0) + count
        end

        # Generates a key for the given marker attributes
        # @param source_value [String] The source value of the marker
        # @param model_namespace [String] The model namespace of the marker
        # @param model_config [String] The model configuration of the marker
        # @param workspace_api_name [String] The workspace API name of the marker
        # @return [String] The generated key
        def generate_marker_key(source_value, model_namespace, model_config, workspace_api_name)
          "#{source_value}|#{model_namespace}|#{model_config}|#{workspace_api_name}"
        end

        # Extracts API markers from the given data
        # @param data [Hash] The data to extract API markers from
        # @return [Array<Hash>] The extracted API markers
        def extract_api_markers(data)
          data.dig(:sandbox_data, :api_markers) || []
        end

        # Returns a map of workspace IDs to API names
        # @return [Hash] The map of workspace IDs to API names
        def workspace_id_api_name_map
          @workspace_id_api_name_map ||= Account.current.workspaces.pluck(:display_id, :api_name).to_h
        end

        def log_marker_processing(module_data_arr)
          module_data_arr.each do |module_data|
            Rails.logger.info(module_data[:model_data].inspect)
            extract_api_markers(module_data).each do |marker|
              Rails.logger.info(marker.inspect)
            end
          end
        end
      end
    end
  end
end
