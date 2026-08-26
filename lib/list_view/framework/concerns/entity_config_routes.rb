# frozen_string_literal: true

module ListView
  module Framework
    module Concerns
      # Route-related configuration for EntityConfig
      # Configurable base route path for API endpoints
      module EntityConfigRoutes
        # Base route path for API endpoints
        # Override in subclass to customize route structure
        # @return [String]
        # @example
        #   'employee_journeys/requests/activities'  # Journey Request Activity
        #   'employee_journeys/requests'             # Journey Request
        #   'itil/changes'                           # Changes
        #   'itil/problems'                          # Problems
        #   'assets'                                 # Assets
        def base_route_path
          raise NotImplementedError, "#{self.class} must implement #base_route_path"
        end

        # Controller namespace for this entity
        # Used for dynamic controller generation
        # @return [String]
        # @example
        #   'ListView::Controllers::Journeys'  # Journeys module
        #   'ListView::Controllers::Changes'   # Changes module
        def controller_namespace
          'ListView::Controllers'
        end

        # Whether routes should use private_routes_for or public routes
        # @return [Symbol] :private or :public
        def route_visibility
          :private
        end
      end
    end
  end
end
