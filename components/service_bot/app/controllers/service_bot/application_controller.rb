# frozen_string_literal: true

module ServiceBot
  class ApplicationController < ApiApplicationController
    include ServiceBot::Engine.routes.url_helpers
    include Rails.application.routes.url_helpers

    def set_locale
      Helpdesk::Utils::LocaleMethods.set_locale
    end

    private

    def engine_url_for
      service_bot_engine.url_for(only_path: false)
    end
  end
end
