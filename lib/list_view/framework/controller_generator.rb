# frozen_string_literal: true

module ListView
  module Framework
    # Auto-generates controller classes from entity config
    # No need for manual controller files!
    class ControllerGenerator
      class << self
        # Generate controller classes for an entity
        # @param entity_key [String] Entity key with module prefix (e.g., 'journeys.journey_request_activity')
        # @return [Hash] Controller class names
        def generate_for(entity_key)
          config = ListView::Framework::EntityRegistry.get_config(entity_key)
          namespace = Object.const_get(config.controller_namespace)

          # Generate FiltersController
          filters_controller = create_filters_controller(namespace, entity_key)

          # Generate PersonalisedColumnsViewsController
          columns_controller = create_columns_controller(namespace, entity_key)

          {
            filters: filters_controller,
            columns: columns_controller
          }
        end

        private

        # Create FiltersController class dynamically
        def create_filters_controller(namespace, entity_key)
          # Use simple entity name for class name
          simple_name = entity_key.split('.').last
          class_name = "#{simple_name.camelize}FiltersController"

          # Return if already exists
          return "#{namespace}::#{class_name}" if namespace.const_defined?(class_name, false)

          # Create new class inheriting from ListView::Controllers::FiltersController
          controller_class = Class.new(ListView::Controllers::FiltersController) do
            # Override the abstract method
            define_method(:infer_entity_from_controller) do
              entity_key
            end
          end

          # Register in namespace
          namespace.const_set(class_name, controller_class)

          "#{namespace}::#{class_name}"
        end

        # Create PersonalisedColumnsViewsController class dynamically
        def create_columns_controller(namespace, entity_key)
          # Use simple entity name for class name
          simple_name = entity_key.split('.').last
          class_name = "#{simple_name.camelize}PersonalisedColumnsViewsController"

          # Return if already exists
          return "#{namespace}::#{class_name}" if namespace.const_defined?(class_name, false)

          # Create new class inheriting from ListView::Controllers::PersonalisedColumnsViewsController
          controller_class = Class.new(ListView::Controllers::PersonalisedColumnsViewsController) do
            # Override the abstract method
            define_method(:infer_entity_from_controller) do
              entity_key
            end
          end

          # Register in namespace
          namespace.const_set(class_name, controller_class)

          "#{namespace}::#{class_name}"
        end
      end
    end
  end
end
