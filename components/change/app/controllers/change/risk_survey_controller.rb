# frozen_string_literal: true

module Change
  class RiskSurveyController < Change::ApplicationController
    include Csat::SurveyServHelper
    include ApplicationHelper
    include Helpdesk::Utils::LocaleMethods

    skip_before_action :load_object
    before_action { |c| c.requires_temp_feature(:itsm_change_risk_survey) }

    PERMITTED_LIST_PARAMS = %i[next_token page_size workspace_id].freeze

    def index
      render_response(RiskSurveyService.call(action: :list, params: list_params))
    end

    def show
      render_response(RiskSurveyService.call(action: :show, params: { survey_id: params[:id] }))
    end

    private

    def validate_filter_params
      super(ApiConstants::WORKSPACE_FIELD | PERMITTED_LIST_PARAMS.map(&:to_s))
    end

    def list_params
      params.slice(*PERMITTED_LIST_PARAMS).to_h.symbolize_keys
    end

    def render_response(response)
      status = response.key?(:success) ? :bad_request : :ok
      render_data(response, status: status)
    end

    def admin_module
      true
    end
  end
end
