# frozen_string_literal: true

module Csat
  class SurveyBulkService < SurveyService
    def bulk_patch_update
      response = make_client_request(
        body: request_params[:request_body],
        config_endpoint_key: :surveys_bulk,
        method: Constants::HTTP_PATCH,
        payload: survey_serv_claims
      )
      return response.body if response.status.eql?(202)
      render_failure_response(response)
    end

    def bulk_delete
      response = make_client_request(
        config_endpoint_key: :surveys_bulk,
        method: Constants::HTTP_DELETE,
        payload: survey_serv_claims,
        params: { survey_ids: request_params[:survey_ids] }
      )
      return response.body if response.status.eql?(202)
      render_failure_response(response)
    end

    def workspace_ids
      "#{Workspace.current.display_id}"
    end
  end
end
