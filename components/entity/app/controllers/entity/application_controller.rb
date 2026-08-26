# frozen_string_literal: true

module Entity
  class ApplicationController < ApiApplicationController
    before_action :check_multi_entity_ui

    private

    def engine_url_for
      entity_engine.url_for(only_path: false)
    end

    def check_multi_entity_ui
      render_request_error(:require_feature, 403) unless current_account.multi_entity_ui?
    end
  end
end
