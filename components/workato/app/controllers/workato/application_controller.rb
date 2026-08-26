# frozen_string_literal: true

module Workato
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      workato_engine.url_for(only_path: false)
    end

    def feature_name
      :connector_apps
    end
  end
end
