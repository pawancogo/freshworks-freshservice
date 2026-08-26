# frozen_string_literal: true

module Csat
  class SurveySandboxService < SurveyService
    include SurveySandboxHelper

    def create
      begin
        response = make_client_request(
          body: request_params[:survey],
          config_endpoint_key: :surveys,
          payload: payload_with_user_privileges.merge(
            global_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s,
            primary_workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s,
          ),
          method: 'post',
          params: {
            survey_state: request_params[:survey_state],
            created_at: request_params[:created_at],
            updated_at: request_params[:updated_at]
          }.compact,
          headers: headers)
      rescue Circuitbox::ServiceFailureError => e
        return { limit_reached: true } if e.message.include?('Resource limit exhausted')  # survey serv sends "Resource limit reached" error if allowed survey limit is reached

        Rails.logger.error("Could not create survey - #{e.message} - #{e.backtrace.first}")
        return { success: false }
      end

      return render_response(response.body) if response.status.eql?(201)
      return { duplicate_name: true } if response.body&.include?('Duplicate survey name')
      render_failure_response(response)
    end

    def update
      response = make_client_request(
        body: request_params[:survey],
        config_endpoint_key: :survey_detail,
        placeholder_url_params: { surveyId: request_params[:survey_id] },
        payload: payload_with_user_privileges,
        params: {
          survey_state: request_params[:survey_state],
          created_at: request_params[:created_at],
          updated_at: request_params[:updated_at]
        }.compact,
        method: 'put',
        headers: headers)
      return render_response(response.body) if response.status.eql?(200)
      render_failure_response(response)
    end

    def list_translations
      response = make_client_request(
        config_endpoint_key: :survey_translations,
        payload: survey_serv_claims,
        method: 'get',
        placeholder_url_params: { surveyId: request_params[:survey_id] })
      return response.body['survey_translation_info'] if response.status.eql?(200)
      render_failure_response(response)
    end

    def import_translation
      file = Faraday::UploadIO.new(StringIO.new(URI(request_params[:link]).read), 'application/x-yaml') if request_params[:link]
      response = make_client_request(
        body: { file: file},
        config_endpoint_key: :survey_translation_language,
        payload: payload_with_user_privileges,
        method: 'post',
        placeholder_url_params: { surveyId: request_params[:survey_id], language: request_params[:language] },
        params: { is_enabled: request_params[:is_enabled] },
        headers: headers,
        multipart: true
      )
      return render_response(response.body) if response.status.eql?(200)
      render_failure_response(response)
    end

    def remove_translation
      response = make_client_request(
        config_endpoint_key: :survey_translation_language,
        payload: payload_with_user_privileges,
        method: 'delete',
        placeholder_url_params: { surveyId: request_params[:survey_id], language: request_params[:language] },
        headers: headers)
      return {} if response.status.eql?(200)
      render_failure_response(response)
    end

    def activate
      response = make_client_request(
        config_endpoint_key: :survey_activate,
        payload: payload_with_user_privileges,
        method: 'put',
        placeholder_url_params: { surveyId: request_params[:survey_id] },
        headers: headers)
      return {} if response.status.eql?(202)
      render_failure_response(response)
    end

    def pause
      response = make_client_request(
        config_endpoint_key: :survey_pause,
        payload: payload_with_user_privileges,
        method: 'put',
        placeholder_url_params: { surveyId: request_params[:survey_id] },
        headers: headers)
      return {} if response.status.eql?(202)
      render_failure_response(response)
    end

    private

    def payload_with_user_privileges(workspace_id: current_workspace_display_id)
      super.merge(current_user ? { user_id: current_user.id } : {})
    end

    def headers(workspace_id: current_workspace_display_id)
      { 'ss-workspace-id' => workspace_id.to_s }
    end
  end
end
