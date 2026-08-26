# frozen_string_literal: true

module Ocs
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      ocs_engine.url_for(only_path: false)
    end
  end
end
