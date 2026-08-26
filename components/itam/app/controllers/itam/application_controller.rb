# frozen_string_literal: true
module Itam
  class ApplicationController < ApiApplicationController
    include Itam::Engine.routes.url_helpers

    private

    def engine_url_for
      itam_engine.url_for(only_path: false)
    end
  end
end
