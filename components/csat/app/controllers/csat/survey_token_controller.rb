# frozen_string_literal: true

module Csat
  class SurveyTokenController < Csat::ApplicationController
    skip_before_action :load_object, only: :token, raise: false

    def token
      response = TenantService.call(action: :create_session)
      status = response.key?(:survey_token) ? :ok : :bad_request
      render_data(response, status: status)
    end

    private

    def admin_module
      true
    end
  end
end
