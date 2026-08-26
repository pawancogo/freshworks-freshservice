# frozen_string_literal: true

module Pom
  class ApplicationController < ::ApiApplicationController #Pom.base_controller.constantize

    private

    def engine_url_for
      pom_engine.url_for(only_path: false)
    end
  end
end
