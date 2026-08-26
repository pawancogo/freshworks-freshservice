# frozen_string_literal: true

module Csat
  class SurveyService < ::ApplicationService
    include SurveyServHelper
    attr_reader :action, :account_id, :request_params

    def initialize(action:, params: {})
      @action = action
      @account_id = current_account.id
      @request_params = params.merge({ skip_user_privilege: true })
    end

    def call
      safe_send(action)
    end

    private

    def list
      params = default_survey_params.merge(
        next_token: request_params[:next_token],
        include_translations: !!request_params[:include_translations],
        include_questions: !!request_params[:include_questions],
      ).compact
      [:api_name, :theme_type, :workspace_id, :page_size].each do |key|
        params[key] = request_params[key] if request_params[key].present?
      end
      response = make_client_request(
        config_endpoint_key: :surveys,
        payload: payload_with_user_privileges,
        method: 'get',
        params: params,
        headers: headers)
      return render_response(response.body) if response.status.eql?(200)
      render_failure_response(response)
    end

    def search
      return { success: false } if request_params[:term].blank? || request_params[:term].length <= 1
      params = default_survey_params.merge({ term: request_params[:term], page: request_params[:page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page] })
      response = make_client_request(
        config_endpoint_key: :surveys_search,
        payload: payload_with_user_privileges,
        method: 'get',
        params: params,
        headers: headers)
      return render_response(response.body) if response.status.eql?(200)
      render_failure_response(response)
    end

    def show
      custom_headers = request_params[:workspace_id] ? { 'ss-workspace-id' => request_params[:workspace_id].to_s } : headers
      response = make_client_request(
        config_endpoint_key: :survey_detail,
        placeholder_url_params: { surveyId: request_params[:survey_id] },
        payload: payload_with_user_privileges,
        method: 'get',
        params: request_params[:survey_id.to_s],
        headers: custom_headers)
      return { survey: response.body } if response.status.eql?(200)
      render_failure_response(response)
    end

    def delete
      response = make_client_request(
        config_endpoint_key: :survey_detail,
        placeholder_url_params: { surveyId: request_params[:survey_id] },
        payload: survey_serv_claims,
        method: 'delete',
        params: request_params[:survey_id.to_s])
      return { success: true } if response.status.eql?(200)
      render_failure_response(response)
    end

    def delete_response
      response = make_client_request(
        config_endpoint_key: :survey_response,
        placeholder_url_params: { surveyId: request_params[:survey_id], responseId: request_params[:response_id] },
        payload: survey_serv_claims,
        method: 'delete')
      return { success: true } if response.status.eql?(200)
      render_failure_response(response)
    end

    def count
      response = make_client_request(
        config_endpoint_key: :surveys_count,
        payload: payload_with_user_privileges(workspace_id: request_params[:workspace_id]),
        method: 'get',
        headers: { 'ss-workspace-id' => request_params[:workspace_id] }
      )
      return render_response(response.body) if response.status.eql?(200)
      render_failure_response(response)
    end

    def email_embed
      response = make_client_request(
        config_endpoint_key: :surveys_email_embed,
        body: { survey_id: request_params[:survey_id], survey_collector_id: request_params[:survey_collector_id], language: request_params[:language] || current_user&.language },
        payload: survey_serv_claims,
        method: 'post',
        params: request_params[:survey_id.to_s])
      return response.body if response.status.eql?(200)
      render_failure_response(response)
    end

    def survey_response
      include_survey = request_params.key?(:include_survey) ? request_params[:include_survey] : true
      response = make_client_request(
        config_endpoint_key: :survey_response,
        placeholder_url_params: { surveyId: request_params[:survey_id], responseId: request_params[:response_id] },
        payload: survey_serv_claims,
        method: 'get',
        params: { include_survey: include_survey, language: Constants::SURVEY_SERV_LANAGUAGE_MAP.fetch(request_params[:language]) { request_params[:language] } })
      return response.body if response.status.eql?(200)
      render_failure_response(response)
    end

    def adhoc_survey_trigger
      method_name = request_params[:worker] ? :make_client_request_worker : :make_client_request
      response = send(method_name,
        body: request_params[:request_body],
        config_endpoint_key: :adhoc_trigger,
        placeholder_url_params: { surveyId: request_params[:survey_id], surveyCollectorId: request_params[:channel_id], contactId: request_params[:contact_id] },
        payload: survey_serv_claims,
        method: Constants::HTTP_POST
      )
      return response.body if response.status.between?(200, 202)
      render_failure_response(response)
    end

    def upload_image
      image_content = get_image_content(request_params[:image_file])
      return { success: true } if image_content.blank?  # assume success if image does not exist

      response = make_client_request(
        body: { file: Faraday::UploadIO.new(StringIO.new(image_content), request_params[:mime_type], request_params[:filename]) },
        config_endpoint_key: :survey_upload_image,
        payload: payload_with_user_privileges,
        method: 'post',
        placeholder_url_params: { surveyId: request_params[:survey_id], imageType: request_params[:image_type] },
        headers: headers,
        params: { update_survey: true },
        multipart: true
      )
      return { success: true } if response.status.eql?(200)
      render_failure_response(response)
    end

    def survey_question_upload_image
      response = make_client_request(
        body: { file: request_params[:image_file] },
        config_endpoint_key: :survey_question_upload_image,
        payload: survey_serv_claims,
        method: 'post',
        placeholder_url_params: { surveyId: request_params[:survey_id], questionId: request_params[:question_id] },
        multipart: true
      )
      return { image_url: response.body } if response.status.eql?(200)
      render_failure_response(response)
    end

    def survey_question_update
      response = make_client_request(
        body: request_params[:question],
        config_endpoint_key: :survey_question,
        payload: survey_serv_claims,
        method: 'put',
        placeholder_url_params: { surveyId: request_params[:survey_id], questionId: request_params[:question_id] }
      )
      return { success: true } if response.status.eql?(200)
      render_failure_response(response)
    end

    def load_survey_translation
      response = make_client_request(
        method: 'post',
        config_endpoint_key: :audit_log_translations,
        payload: survey_serv_claims,
        body: Constants::SURVEY_TRANSLATION_CONSTANTS.keys,
        params: { language: request_params[:language] }
      )
      return response.body if response.status.eql?(200)

      render_failure_response(response)
    end

    def default_survey_params
      { state: request_params[:state] || Constants::STATUS_ACTIVE_PAUSE_SURVEYS, page_size: request_params[:per_page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page] }
    end

    def render_response(response)
      response[:meta] = response.delete('_links')
      response
    end

    def workspace_ids
      return super if [:show, :upload_image].include?(action)
      current_workspace_id = "#{Workspace.current.display_id}"
      return current_workspace_id if Workspace.single_workspace_mode || current_workspace_id.to_i.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      "#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}," + current_workspace_id
    end
  end
end
