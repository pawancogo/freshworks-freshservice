# frozen_string_literal: true

module Support
  module V2
    module Journey
      class TasksController < Support::V2::BaseController
        before_action :handle_params, only: [:update]
        include JourneyTasksConcern

        ALLOWED_PARAMS = %i[custom_fields status source manual_override additional_data].freeze

        private

        def include_meta?
          true
        end

        def filter_applicable?
          true
        end

        def show_blueprint_view
          :journey_support_api_show
        end

        def render_success(data)
          render(json: data)
        end

        def render_error(error_text, code)
          Rails.logger.tagged('JOURNEYS')  do
            Rails.logger.error("#{error_text} (status: #{code})")
          end
          render json: { error: error_text }, status: code
        end

        def handle_params
          params[:it_task] = params.require(:it_task).slice(*ALLOWED_PARAMS)
        end
      end
    end
  end
end
