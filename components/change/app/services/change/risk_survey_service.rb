# frozen_string_literal: true

module Change
  class RiskSurveyService < Csat::SurveyService
    def module_type
      :risk
    end

    def update_risk_settings
      survey_id = request_params[:survey_id]

      show_response = show
      return show_response if show_response.key?(:success)

      survey = show_response[:survey]
      survey.delete('id')
      survey['risk_settings'] = request_params[:risk_settings]

      put_response = make_client_request(
        config_endpoint_key: :survey_detail,
        placeholder_url_params: { surveyId: survey_id },
        payload: survey_serv_claims,
        method: 'put',
        body: survey
      )
      return { success: true } if put_response.status.eql?(200)

      render_failure_response(put_response)
    end
  end
end
