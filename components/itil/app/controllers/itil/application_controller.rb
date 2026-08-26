# frozen_string_literal: true

module Itil
  class ApplicationController < ApiApplicationController
  	private

    def engine_url_for
      itil_engine.url_for(only_path: false)
    end
  end
end
