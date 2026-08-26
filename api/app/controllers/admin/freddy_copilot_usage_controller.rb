# frozen_string_literal: true

module Admin
  class FreddyCopilotUsageController < ApiApplicationController
    skip_before_action :before_load_object, :load_object, :after_load_object, only: [:index, :assign]
    before_action :require_copilot_addon, only: [:index, :assign]
    before_action :validate_selected_agent_ids, only: :assign

    def index
      load_objects(fetch_recommended_agents[:agents])
      render_data(build_response, status: :ok)
    end

    def assign
      agent_ids = params[:selected_agent_ids]
      requested_count = agent_ids.count

      return unless validate_license_availability(requested_count)
      return if current_user_in_selection?(agent_ids)

      enqueue_assignment_job(agent_ids)
    rescue => e
      Rails.logger.error "[FreddyCopilotUsageController] Error in assign: #{e.message}"
      render_base_error(:internal_error, 500)
    end

    private

    def validate_license_availability(requested_count)
      available = current_account.available_co_pilot_count
      return true if requested_count <= available

      render_insufficient_licenses(requested_count)
      false
    end

    def render_insufficient_licenses(requested_count)
      render_request_error(
        :insufficient_copilot_licenses,
        400,
        available: current_account.available_co_pilot_count,
        requested: requested_count
      )
    end

    def enqueue_assignment_job(agent_ids)
      SidekiqWorker.enqueue(
        Admin::CopilotLicenseAssignmentWorker,
        {
          account_id: current_account.id,
          agent_ids: agent_ids,
          current_user_id: current_user.id
        }
      )

      render_data({}, status: :accepted)
    rescue => e
      Rails.logger.error "[FreddyCopilotUsageController] Error enqueuing copilot license assignment: #{e.message}"
      raise
    end

    def require_copilot_addon
      render_request_error(:require_feature, 403, feature: 'Freddy Copilot') unless current_account.freddy_copilot_addon?
    end

    def validate_selected_agent_ids
      return if params[:selected_agent_ids].present?

      render_request_error(:missing_params, 400)
    end

    def current_user_in_selection?(agent_ids)
      is_present = agent_ids.include?(current_user&.agent&.id&.to_s)
      render_request_error(:cannot_assign_to_self, 400) if is_present
      is_present
    end

    def fetch_recommended_agents
      @fetch_recommended_agents ||= Admin::CopilotAgentRecommendationService
        .new(account: current_account, user: current_user)
        .call(limit: current_account.available_co_pilot_count)
    end

    def build_response
      Admin::CopilotUsageResponseBuilder.new(
        account: current_account,
        scoper_result: fetch_recommended_agents[:agents],
        items: @items,
        per_page: per_page,
        page: page,
        ticket_counts: fetch_recommended_agents[:ticket_counts] || {}
      ).call
    end
  end
end
