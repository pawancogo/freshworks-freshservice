# frozen_string_literal: true

module ListView
  module Framework
    # Factory for entity configurations with auto-discovery
    # Truly generic - works for ALL modules (Journeys, Changes, Problems, Assets, etc.)
    #
    # Auto-discovery scans lib/list_view/configs/{module}/*_config.rb
    # and registers all EntityConfig subclasses automatically.
    #
    # Example structure:
    #   lib/list_view/configs/journeys/journey_request_config.rb
    #   lib/list_view/configs/changes/change_config.rb
    #   lib/list_view/configs/problems/problem_config.rb
    class EntityRegistry
      class << self
        # Auto-discover and register all entity configs across ALL modules
        # @param module_filter [String, nil] Optional module name to filter (e.g., 'journeys')
        # @return [Hash] The discovered configs
        def auto_discover!(module_filter: nil)
          @configs = {}

          configs_dir = Rails.root.join('lib/list_view/configs')

          Rails.logger.info "[ListView] Auto-discovering entity configs in: #{configs_dir}"

          # Scan all module directories
          Dir.glob("#{configs_dir}/**/*_config.rb").each do |file_path|
            begin
              # Extract module and config info from path
              # e.g., .../configs/journeys/journey_request_config.rb
              relative_path = file_path.sub("#{configs_dir}/", '')
              parts = relative_path.split('/')

              # Extract module name from directory
              module_name = parts.first # 'journeys', 'changes', etc.

              # Skip if filtering by specific module
              next if module_filter && !module_name.casecmp(module_filter.to_s).zero?

              # Extract filename and class name
              filename = File.basename(file_path, '.rb')
              class_name = filename.camelize

              # Build full class name with module namespace
              # ListView::Configs::Journeys::JourneyRequestConfig
              full_class_name = "ListView::Configs::#{module_name.camelize}::#{class_name}"

              # Load the file (use load instead of require_dependency for Rails 6+)
              # load file_path

              # Get the class
              config_class = full_class_name.constantize

              # Only register if it's an EntityConfig subclass
              if config_class < ListView::Framework::EntityConfig
                # Entity key with module prefix: journeys.journey_request
                simple_entity_name = class_name.gsub(/Config$/, '').underscore
                entity_key = "#{module_name}.#{simple_entity_name}"

                # Register!
                @configs[entity_key] = full_class_name

                # Successfully registered
              else
                Rails.logger.warn "[ListView] Skipped (not EntityConfig): #{full_class_name}"
              end

            rescue NameError => e
              Rails.logger.error "[ListView] Failed to load config #{file_path}: #{e.message}"
            rescue StandardError => e
              Rails.logger.error "[ListView] Error processing config #{file_path}: #{e.message}"
            end
          end

          Rails.logger.info "[ListView] Registered #{@configs.count} entities: #{@configs.keys.join(', ')}"

          @configs.freeze
        end

        # Get configuration for an entity
        # @param entity_key [String] The entity key with module prefix (e.g., 'journeys.journey_request')
        # @return [EntityConfig] The configuration instance
        # @raise [ArgumentError] If entity is not registered
        def get_config(entity_key)
          # Ensure configs are loaded
          configs = @configs || auto_discover!

          config_class_name = configs[entity_key.to_s]

          unless config_class_name
            raise ArgumentError,
                  "Unknown entity: '#{entity_key}'. " \
                  "Supported: #{configs.keys.join(', ')}"
          end

          # Constantize and instantiate
          config_class = config_class_name.constantize
          config_class.new(entity_key)
        rescue NameError => e
          raise ArgumentError,
                "Config class '#{config_class_name}' not found. " \
                "Error: #{e.message}"
        end

        # Get list of all supported entity keys
        # @return [Array<String>] List of entity identifiers (e.g., ['journeys.journey_request', 'changes.change'])
        def supported_entities
          configs = @configs || auto_discover!
          configs.keys
        end

        # Get all entities for a specific module
        # @param module_name [String] Module name (e.g., 'journeys', 'changes')
        # @return [Array<String>] Entity keys for that module
        def entities_for_module(module_name)
          configs = @configs || auto_discover!
          prefix = "#{module_name.downcase}."
          configs.keys.select { |k| k.start_with?(prefix) }
        end

        # Get all modules that have registered entities
        # @return [Array<String>] List of module names (e.g., ['journeys', 'changes', 'problems'])
        def supported_modules
          configs = @configs || auto_discover!
          configs.keys.map { |k| k.split('.').first }.uniq.sort
        end

        # Check if an entity is supported
        # @param entity_key [String] The entity key to check
        # @return [Boolean]
        def supported?(entity_key)
          supported_entities.include?(entity_key.to_s)
        end

        # Check if a module has any registered entities
        # @param module_name [String] Module name to check
        # @return [Boolean]
        def module_supported?(module_name)
          supported_modules.include?(module_name.to_s.downcase)
        end

        # Manually register an entity (useful for testing or overrides)
        # @param entity_key [String] The entity key with module prefix
        # @param config_class_name [String] The config class name
        # @return [void]
        def register(entity_key, config_class_name)
          raise ArgumentError, "config_class_name must be a String" unless config_class_name.is_a?(String)

          @configs ||= {}
          @configs[entity_key.to_s] = config_class_name

          # Manually registered entity
        end

        # Clear the registry (useful for testing)
        # @return [void]
        def clear!
          @configs = nil
        end
      end
    end
  end
end
