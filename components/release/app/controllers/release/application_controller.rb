# frozen_string_literal: true

module Release
  class ApplicationController < ApiApplicationController
  	private

    def engine_url_for
      release_engine.url_for(only_path: false)
    end
  end
end
