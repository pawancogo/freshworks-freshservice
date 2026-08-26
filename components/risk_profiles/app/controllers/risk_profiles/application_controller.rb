# frozen_string_literal: true

module RiskProfiles
  class ApplicationController < ApiApplicationController
    include ::RiskProfiles::Engine.routes.url_helpers

    private

    def engine_url_for
      risk_profiles_engine.url_for(only_path: false)
    end
  end
end
