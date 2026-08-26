# frozen_string_literal: true

module Sla
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      sla_engine.url_for(only_path: false)
    end
  end
end
