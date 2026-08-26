# frozen_string_literal: true

module Journeys
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      journeys_engine.url_for(only_path: false)
    end

    def allowed_to_access?
      return (current_user&.privilege?(:view_journey_requests) || current_user&.privilege?(:admin_tasks))
    end

    def feature_name
      :journeys
    end
  end
end
