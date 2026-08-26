# frozen_string_literal: true

module Communication
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      communication_engine.url_for(only_path: false)
    end
  end
end
