# frozen_string_literal: true
module Copilot
  class TranslatorMetricsHandler
    include Freddy::FreddyCopilotMetricsConcern
    def initialize(params:)
      @params = params
      @user = User.current
      @metric_type = params[:metric_type] || ""
      @ticket_id = params[:module_id] || nil
    end

    def call
      return unless @user.copilot_abilities_role?
      push_copilot_reports
      log_copilot_metrics(
        event_type: @metric_type,
        context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:TRANSLATION],
        ticket_ids: @ticket_id,
        extra_params: copilot_log_extra_params
      )
    end

    private

    def push_copilot_reports
      Freddy::GenerativeAi::PushToCentral.new(model_properties: copilot_model_properties).call
    end

    def copilot_log_extra_params
      {
        'module_name' => @params[:module_name].presence || 'Ticket',
        'module_id' => @ticket_id,
        'user_id' => @user.id,
        'detected_language' => @params[:detected_language],
        'changed_language' => @params[:changed_language],
        'reply_translation_disabled' => @params[:reply_translation_disabled]
      }.compact
    end

    def copilot_model_properties
      {
        id: @user.id,
        feature_type: Freddy::CopilotConstants::FEATURE_TYPES[:TRANSLATOR],
        feature_type_id: Freddy::CopilotConstants::FEATURE_TYPE_IDS[:translation],
        action: @metric_type,
        module_id: ticket&.id,
        module_name: @params[:module_name],
        event_type: @params[:event_type],
        copilot_usage_workspace: workspace_id
      }
    end

    def ticket
      @_ticket ||= Account.current.tickets.find_by(display_id: @params[:module_id])
    end

    def workspace_id
      ticket&.workspace_id
    end
  end
end
