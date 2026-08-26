# frozen_string_literal: true

module Csat
  class RiskTokenController < Csat::ApplicationController
    skip_before_action :load_object, only: :token, raise: false
    before_action { |c| c.requires_temp_feature(:itsm_change_risk_survey) }

    def token
      response = TenantService.call(action: :create_session, module_type: :risk)
      status = response.key?(:survey_token) ? :ok : :bad_request
      render_data(response, status: status)
    end

    private

    def admin_module
      true
    end
  end
end
