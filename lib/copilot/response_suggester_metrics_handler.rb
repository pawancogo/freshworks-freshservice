# frozen_string_literal: true
module Copilot
  class ResponseSuggesterMetricsHandler
    include Freddy::FreddyCopilotMetricsConcern

    METRICS = %w[reply_using_ai_button_click response_suggester_callback trs_dropdown_clicked].freeze

    def initialize(params:)
      @params = params
      @user = User.current
      @metric_type = params[:metric_type] || ""
      @ticket_id = params[:module_id] || nil
    end

    def call
      return unless feature_eligible_for_metrics?
      log_copilot_metrics(event_type: @metric_type, context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:RESPONSE_SUGGESTER], ticket_ids: @ticket_id, extra_params: @params)
      send_copilot_analytics
    end

    private

    def feature_eligible_for_metrics?
      return false unless @user.copilot_abilities_role?
      !@metric_type.eql?('copilot_user_with_trs_access') || @user.privilege?(:reply_suggester)
    end

    def send_copilot_analytics
      return unless METRICS.include?(@metric_type)

      copilot_params = {
        action: @metric_type,
        context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:RESPONSE_SUGGESTER],
        ticket_id: @ticket_id,
        user_id: @user.id
      }
      copilot_params[:intent] = @params['intent'] if @params['intent'].present?
      Freddy::CopilotReportsGenerate.new(params: copilot_params).call
    end
  end
end
