# frozen_string_literal: true

require_relative 'base_api_helper'

module Integration
  module RiskSurveyApiHelper
    include Integration::BaseApiHelper

    RISK_SURVEYS_PATH = '/api/_/risk/surveys'

    def list_risk_surveys(headers: {}, **query_params)
      get RISK_SURVEYS_PATH, params: compact_params(**query_params), headers: headers
      parse_response_body
    end

    def get_risk_survey(id:, headers: {})
      get "#{RISK_SURVEYS_PATH}/#{id}", headers: headers
      parse_response_body
    end
  end
end
