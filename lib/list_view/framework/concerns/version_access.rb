# frozen_string_literal: true

module ListView
  module Framework
    module Concerns
      # Version access control for ListView Framework
      # Checks if entity should be accessible based on feature flags
      module VersionAccess
        extend ActiveSupport::Concern

        private

        # Check if entity should be accessible based on feature flags
        # - Journey Request (v2): Requires esm_jr_contextual_fields? to be true
        # - Journey Request Activity: Requires esm_jnys_activity_list? to be true
        # - Other entities: No check needed
        def check_version_access
          entity_key = infer_entity_from_controller

          # Check for journey request v2 (contextual fields support)
          if entity_key == 'journeys.journey_request'
            unless Account.current.esm_jr_contextual_fields?
              render_request_error(:access_denied, 403)
              return false
            end
          end

          # Check for journey request activity
          if entity_key == 'journeys.journey_request_activity'
            unless Account.current.esm_jnys_activity_list?
              render_request_error(:access_denied, 403)
              return false
            end
          end

          true
        end
      end
    end
  end
end
