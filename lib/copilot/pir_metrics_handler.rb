# frozen_string_literal: true

module Copilot
  class PirMetricsHandler
    include Freddy::FreddyCopilotMetricsConcern

    METRICS = %w[suggested_response_accepted].freeze

    def initialize(params:)
      @params = params
      @user = User.current
      @metric_type = params[:metric_type] || ""
      @ticket_id = params[:ticket_id] || nil
    end

    def call
      return unless @user&.copilot_abilities_role?
      log_copilot_metrics(event_type: @metric_type, context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:FREDDY_PIR], ticket_ids: @ticket_id, extra_params: @params)
      send_copilot_analytics
    end

    private

    def send_copilot_analytics
      return unless METRICS.include?(@metric_type)
      Freddy::CopilotReportsGenerate.new(params: {
        action: @metric_type,
        context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:FREDDY_PIR],
        ticket_id: @ticket_id,
        user_id: @user.id
      }).call
    end
  end
end
