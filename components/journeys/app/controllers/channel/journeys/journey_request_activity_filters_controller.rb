# frozen_string_literal: true

module Channel
  module Journeys
    # Channel API for journey request activity filters (index, show).
    # Mirrors api/channel/employee_journeys/requests/filters pattern:
    # delegates to ListView filters logic with InternalServicesConcern for channel auth.
    class JourneyRequestActivityFiltersController < ListView::Controllers::FiltersController
      include ::Channel::Internal::InternalServicesConcern
      skip_before_action :check_privilege, raise: false

      private

      def infer_entity_from_controller
        'journeys.journey_request_activity'
      end
    end
  end
end
