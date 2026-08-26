# frozen_string_literal: true

module Csat
  class SurveyCollectorService < SurveySandboxService
    def bulk_fetch_collectors
      response = make_client_request(
        config_endpoint_key: :survey_collectors_bulk,
        payload: survey_serv_claims,
        method: 'get',
        placeholder_url_params: { surveyId: request_params[:survey_id] },
        params: { collectorIds: request_params[:collector_ids] })
      return response.body['surveyCollectors'] if response.status.eql?(200)
      render_failure_response(response)
    end

    def remove_collector
      response = make_client_request(
        config_endpoint_key: :survey_collector,
        payload: survey_serv_claims,
        method: 'delete',
        placeholder_url_params: { surveyId: request_params[:survey_id], surveyCollectorId: request_params[:survey_collector_id]  })
      return {} if response.status.eql?(200)
      render_failure_response(response)
    end

    def update_collector
      response = make_client_request(
        body: request_params[:survey_collector],
        config_endpoint_key: :survey_collector,
        payload: survey_serv_claims,
        method: 'put',
        placeholder_url_params: { surveyId: request_params[:survey_id], surveyCollectorId: request_params[:survey_collector_id]  })
      return render_response(response.body) if response.status.eql?(200)
      render_failure_response(response)
    end

    def fetch_email_template
      response = make_client_request(
        config_endpoint_key: :survey_collector_email_template,
        payload: survey_serv_claims,
        method: 'get',
        placeholder_url_params: { surveyId: request_params[:survey_id], surveyCollectorId: request_params[:survey_collector_id] },
        params: { language: request_params[:language] })
      return render_response(response.body) if response.status.eql?(200)
      render_failure_response(response)
    end

    def add_collector
      response = make_client_request(
        body: request_params[:survey_collector],
        config_endpoint_key: :survey_collectors,
        payload: survey_serv_claims,
        method: 'post',
        placeholder_url_params: { surveyId: request_params[:survey_id] })
      return render_response(response.body) if response.status.eql?(200)
      render_failure_response(response)
    end
  end
end
