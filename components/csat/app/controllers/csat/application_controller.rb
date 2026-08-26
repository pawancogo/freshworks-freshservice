# frozen_string_literal: true

module Csat
  class ApplicationController < ApiApplicationController
    before_action :check_feature
    private

    def engine_url_for
      csat_engine.url_for(only_path: false)
    end

    def check_feature
      return if current_account.csat_survey_serv?
      render_request_error(:require_feature, :forbidden, feature: :csat_survey_serv)
    end
  end
end
