# frozen_string_literal: true

module Change
  class ApplicationController < ApiApplicationController
  	private

    def engine_url_for
      change_engine.url_for(only_path: false)
    end
  end
end
