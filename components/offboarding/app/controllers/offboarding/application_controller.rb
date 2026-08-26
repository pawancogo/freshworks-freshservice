# frozen_string_literal: true

module Offboarding
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      offboarding_engine.url_for(only_path: false)
    end

    def feature_name
      :offboarding
    end
  end
end
