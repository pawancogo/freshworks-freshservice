# frozen_string_literal: true

module Copilot
  class TicketFieldSuggesterMetricsHandler
    include Freddy::FreddyCopilotMetricsConcern

    # Metrics that should be sent to Central Analytics
    METRICS = %w[group_accepted category_accepted priority_accepted impact_accepted urgency_accepted].freeze

    def initialize(params:)
      @params = params
      @user = User.current
      @metric_type = params[:metric_type] || ""
      @ticket_id = params[:module_id] || nil
    end

    def call
      return unless @user&.copilot_abilities_role?

      log_copilot_metrics(
        event_type: @metric_type,
        context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:TICKET_FIELD_SUGGESTER],
        ticket_ids: @ticket_id
      )
      send_copilot_analytics
    end

    private

    def send_copilot_analytics
      return unless METRICS.include?(@metric_type)

      Freddy::CopilotReportsGenerate.new(params: {
        action: @metric_type,
        context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:TICKET_FIELD_SUGGESTER],
        ticket_id: @ticket_id,
        user_id: @user.id
      }).call
    end
  end
end
