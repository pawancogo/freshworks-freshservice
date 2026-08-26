# frozen_string_literal: true

module IntelligentAssignment
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      intelligent_assignment_engine.url_for(only_path: false)
    end
  end
end
