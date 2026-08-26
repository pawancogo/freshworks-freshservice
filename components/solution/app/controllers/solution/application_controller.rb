# frozen_string_literal: true

module Solution
  class ApplicationController < ApiApplicationController
    before_action :set_solution_locale

  	private

    def engine_url_for
      solution_engine.url_for(only_path: false)
    end

    def set_solution_locale
      Solution::Language.set_solution_language(params[:language])
    end
  end
end
