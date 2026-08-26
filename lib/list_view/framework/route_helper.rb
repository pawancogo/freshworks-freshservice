# frozen_string_literal: true

module ListView
  module Framework
    # Helper to auto-generate routes for entities
    # Zero-config: Just call register_all_entities and it discovers everything!
    class RouteHelper
      class << self
        # Auto-register routes for ALL discovered entities
        # @param router [ActionDispatch::Routing::Mapper] Rails router
        # @param module_filter [String, nil] Optional module name to filter (e.g., 'journeys')
        # @return [void]
        def register_all_entities(router, module_filter: nil)
          # Get all discovered entities (optionally filtered by module)
          entities = if module_filter
            ListView::Framework::EntityRegistry.entities_for_module(module_filter)
          else
            ListView::Framework::EntityRegistry.supported_entities
          end

          # NOTE: We register ALL routes regardless of feature flags
          # Feature flag checks are handled at runtime by the controller's check_version_access
          # This ensures routes are always available, and the controller returns 403 when feature is disabled
          Rails.logger.info "[ListView] Auto-registering routes for #{entities.count} entities"

          # Register routes for each entity
          entities.each do |entity_key|
            begin
              register_entity(router, entity_key)
            rescue StandardError => e
              Rails.logger.error "[ListView] Failed to register routes for #{entity_key}: #{e.message}"
            end
          end
        end

        # Register all routes for a single entity
        # @param router [ActionDispatch::Routing::Mapper] Rails router
        # @param entity_key [String] Entity key with module prefix
        def register_entity(router, entity_key)
          config = ListView::Framework::EntityRegistry.get_config(entity_key)

          # Auto-generate controllers if they don't exist
          controllers = ListView::Framework::ControllerGenerator.generate_for(entity_key)

          # Extract base path from config
          base_path = config.base_route_path

          # Extract controller names with full namespace path for Rails routing
          # IMPORTANT: Prefix with '/' to use absolute path from root namespace
          # Without '/', Rails would prepend the current module scope (e.g., 'journeys/')
          # e.g., "ListView::Controllers::JourneyRequestFiltersController" → "/list_view/controllers/journey_request_filters"
          filters_controller_name = '/' + controllers[:filters].underscore.gsub('_controller', '')
          columns_controller_name = '/' + controllers[:columns].underscore.gsub('_controller', '')

          # Generate all routes
          generate_filter_routes(router, base_path, filters_controller_name)
          generate_column_routes(router, base_path, columns_controller_name)
        end

        private

        # Generate filter routes
        def generate_filter_routes(router, base_path, controller_name)
          router.instance_eval do
            resources :filters,
              path: "#{base_path}/filters",
              controller: controller_name,
              only: [:create, :show, :index, :destroy] do
              member do
                put :update
                patch :update
                put :star
                put :unstar
              end
            end
          end
        end

        # Generate column customization routes
        def generate_column_routes(router, base_path, controller_name)
          router.instance_eval do
            # Headers endpoints
            resources :headers,
              path: base_path,
              only: [] do
              collection do
                post :headers, to: "#{controller_name}#save"
                get :headers, to: "#{controller_name}#show"
              end
            end

            # View preference endpoint
            put "#{base_path}/set_view_preference", to: "#{controller_name}#set_view_preference"
          end
        end
      end
    end
  end
end
