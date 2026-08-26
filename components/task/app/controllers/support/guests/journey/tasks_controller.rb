# frozen_string_literal: true
module Support
  module Guests
    module Journey
      class TasksController < ::ApplicationController
        include UserFromToken
        before_action :current_user_present?
        include JourneyTasksConcern
        skip_before_action :check_privilege

        private

        def show_blueprint_view
          :journey_guest_api_show
        end

        def render_success(data)
          render(json: data)
        end

        def include_meta?
          true
        end

        def filter_applicable?
          true
        end

        def current_user
          set_user_from_token(params[:token] || request.headers['Authorization'])
        end

        def current_user_present?
          render_error('Invalid token', :unauthorized) unless current_user
        end

        def render_error(error_text, code)
          Rails.logger.tagged('JOURNEYS')  do
            Rails.logger.error("#{error_text} (status: #{code})")
          end
          render json: { error: error_text }, status: code
        end
      end
    end
  end
end
