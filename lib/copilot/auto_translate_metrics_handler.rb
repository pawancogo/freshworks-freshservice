# frozen_string_literal: true
module Copilot
  class AutoTranslateMetricsHandler
    def initialize(params:)
      @params = params
      @user = User.current
      @metric_type = params[:metric_type] || ""
    end

    def call
      return unless @user.copilot_abilities_role?
      push_auto_translate_metrics
    end

    def push_auto_translate_metrics
      # DEPRECATE: Remove VirtualAgent::Metrics after Copilot migration
      VirtualAgent::Metrics.new(type: :auto_translate, params: @params, source: :freshservice, event_type: @metric_type).call
      Copilot::Metrics.new(type: :auto_translate, params: @params, source: :freshservice, event_type: @metric_type).call
    end
  end
end
