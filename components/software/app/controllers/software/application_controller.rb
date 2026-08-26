# frozen_string_literal: true

module Software
  class ApplicationController < ApiApplicationController
  	include Software::Engine.routes.url_helpers
  	private

    def engine_url_for
      software_engine.url_for(only_path: false)
    end
  end
end
