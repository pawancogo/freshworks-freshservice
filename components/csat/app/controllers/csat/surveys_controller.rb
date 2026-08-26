# frozen_string_literal: true

module Csat
  class SurveysController < Csat::ApplicationController
    include Itil::PlaceHoldersHelper
    include ApplicationHelper
    include SurveyServHelper
    include Helpdesk::Utils::LocaleMethods

    skip_before_action :load_object, only: [:show, :placeholders, :email_embed, :count, :upload_images]
    before_action :validate_params, only: [:search, :placeholders]
    before_action :set_locale, only: :placeholders

    def index
      render_response(SurveyService.call(action: :list, params: { next_token: params[:next_token] }))
    end

    def search
      render_response(SurveyService.call(action: :search, params: { term: params[:q], page: params[:page], per_page: params[:per_page] }))
    end

    def show
      render_response(SurveyService.call(action: :show, params: { survey_id: params[:id] }))
    end

    def count
      global_primary_ws = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
      ss_response = SurveyService.call(action: :count, params: { workspace_id: Workspace.current.display_id })
      return render_response(ss_response) if ss_response[:success] == false

      result = { count: ss_response['count'].to_i }
      return render_response(result) unless Account.current.multi_workspace_mode? && global_primary_ws.include?(Workspace.current.display_id)

      pending_workspace = (Workspace.current.display_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      ss_response = SurveyService.call(action: :count, params: { workspace_id: pending_workspace })
      return render_response(ss_response) if ss_response[:success] == false

      result[:count] += ss_response['count'].to_i
      render_response(result)
    end

    def placeholders
      placeholders_data = params[Constants::FILTER].eql?(Constants::SCHEDULED) ? construct_survey_scheduled_placeholders : construct_survey_transactional_placeholders
      render_data({ placeholders: placeholders_data })
    end

    def email_embed
      render_response(SurveyService.call(action: :email_embed, params: { survey_id: params[:id] }))
    end

    def upload_images
      success = upload_survey_images(params[:id])
      render_response(success ? {} : { success: false })
    end

    private

    def validate_filter_params
      super([ApiConstants::WORKSPACE_FIELD | [:next_token]])
    end

    def validate_params
      params.permit("Csat::Constants::#{action_name.upcase}_SURVEY_FIELDS".constantize)
    end

    def render_response(response)
      status = response.key?(:success) ? :bad_request : :ok
      render_data(response, status: status)
    end

    def permissible(workspace_id, permissible_workspace_ids)
      return super unless show? && Workspace.current.global_workspace?
      return permissible_workspace_ids.present?
    end

    def admin_module
      true
    end
  end
end
