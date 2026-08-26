# frozen_string_literal: true

module TimeOff
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      time_off_engine.url_for(only_path: false)
    end
  end
end
