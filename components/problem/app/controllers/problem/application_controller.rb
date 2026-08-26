# frozen_string_literal: true

module Problem
  class ApplicationController < ApiApplicationController
  	private

    def engine_url_for
      problem_engine.url_for(only_path: false)
    end
  end
end
