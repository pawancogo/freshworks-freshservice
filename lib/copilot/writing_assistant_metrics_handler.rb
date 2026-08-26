# frozen_string_literal: true

module Copilot
  class WritingAssistantMetricsHandler
    include Freddy::FreddyCopilotMetricsConcern

    METRICS = %w[suggested_response_accepted].freeze

    def initialize(params:)
      @params = params
      @user = User.current
      @metric_type = params[:metric_type] || ""
      @ticket_id = params[:module_id] || params[:ticket_id] || nil
    end

    def call
      return unless @user&.copilot_abilities_role?
      log_copilot_metrics(event_type: @metric_type, context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:WRITING_ASSISTANT], ticket_ids: @ticket_id, extra_params: @params)
      send_copilot_analytics
    end

    private

    def send_copilot_analytics
      return unless METRICS.include?(@metric_type)
      copilot_params = {
        action: @metric_type,
        context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:WRITING_ASSISTANT],
        ticket_id: @ticket_id,
        user_id: @user.id
      }
      copilot_params[:intent] = @params[:intent] if @params[:intent].present?
      copilot_params[:article_id] = @params[:article_id] if @params[:article_id].present?
      Freddy::CopilotReportsGenerate.new(params: copilot_params).call
    end
  end
end
