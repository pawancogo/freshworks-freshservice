# frozen_string_literal: true

module Dashboard
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      dashboard_engine.url_for(only_path: false)
    end
  end
end
