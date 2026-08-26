# frozen_string_literal: true

module Support
  module V2
    class PostIncidentReportsController < BaseController
      before_action { check_feature(:major_incident) }
      before_action :validate_params
      before_action :can_view_pir?, only: [:show]

      # GET /support/v2/post-incident-report/:id
      def show
        response = show_service.call
        render_response(
          payload: response[:payload],
          redirect_url: response[:redirect_url]
        )
      end

      # GET /support/v2/post-incident-reports
      def index
        render_response(payload: index_service.call)
      end

      private

      def post_incident_report
        @post_incident_report ||= current_account.post_incident_reports
                                                 .includes(:ticket)
                                                 .find_by!(display_id: params[:id])
      end

      def can_view_pir?
        return not_found unless post_incident_report
        forbidden unless show_service.pir_permission?
      end

      def index_service
        @index_service ||= Support::V2::PostIncidentReports::IndexService.new(params: params)
      end

      def show_service
        @show_service ||= Support::V2::PostIncidentReports::ShowService.new(post_incident_report: post_incident_report)
      end

      def validate_params
        # Permit allowed query parameters (support both wf_* and standard parameter names)
        params.permit(*Support::V2::PostIncidentReportConstants::PERMITTED_PARAMS)

        validation = Support::V2::PostIncidentReportParamsValidation.new(
          params.to_unsafe_h.merge(action: action_name)
        )
        return if validation.valid?

        error_message = validation.errors_array.map { |e| "#{e[:field]}: #{e[:message]}" }.join('; ')
        unprocessable_entity(message: error_message)
      end
    end
  end
end
