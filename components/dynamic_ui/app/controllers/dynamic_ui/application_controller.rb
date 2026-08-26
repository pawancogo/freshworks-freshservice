# frozen_string_literal: true

module DynamicUi
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      dynamic_ui_engine.url_for(only_path: false)
    end
  end
end
