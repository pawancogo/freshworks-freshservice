# frozen_string_literal: true

module Support
  class ApplicationController < ApiApplicationController
    include Support::Engine.routes.url_helpers
    include Rails.application.routes.url_helpers
    private

    def engine_url_for
      support_engine.url_for(only_path: false)
    end
  end
end
