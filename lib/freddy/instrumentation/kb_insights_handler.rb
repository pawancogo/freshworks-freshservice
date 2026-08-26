# frozen_string_literal: true
module Freddy
  module Instrumentation
    class KbInsightsHandler
      CENTRAL_EVENTS = %w[page_opened cue_opened cue_assigned].freeze

      def initialize(params:)
        @params = params
        @user = User.current
      end

      EVENT_DATA_MAP = {
        page_opened: ->(_params) { {event_type: :page_opened} },
        cue_opened: ->(params) { {cue_id: params[:cue_id], event_type: :cue_opened} },
        cue_assigned: ->(params) { {cue_id: params[:cue_id], event_type: :cue_assigned} }
      }.with_indifferent_access

      def kb_insight_enabled?
        EVENT_DATA_MAP.key?(@params[:event_type])
      end

      def call
        return unless kb_insight_enabled?
        # DEPRECATE: Remove VirtualAgent::Metrics after Copilot migration
        VirtualAgent::Metrics.new(type: :kb_insights, params: payload, event_type: @params[:event_type], source: :freshservice).call
        Copilot::Metrics.new(type: :kb_insights, params: payload, event_type: @params[:event_type], source: :freshservice).call
        send_copilot_analytics
      end

      def payload
        EVENT_DATA_MAP[@params[:event_type]].call(@params)
      end

      private

      def send_copilot_analytics
        return unless @user&.copilot_abilities_role?
        return unless CENTRAL_EVENTS.include?(@params[:event_type].to_s)

        model_properties = {
          id: @user.id,
          feature_type: 'KB Insights',
          feature_type_id: Freddy::CopilotConstants::FEATURE_TYPE_IDS[:kb_insights],
          action: @params[:event_type].to_s,
          module_id: @params[:cue_id],
          module_name: 'Knowledge Cue',
          copilot_usage_workspace: @user.agent&.account&.workspaces&.find_by(primary: true)&.display_id
        }
        Freddy::GenerativeAi::PushToCentral.new(model_properties: model_properties).call
      rescue StandardError => e
        Rails.logger.error("Failed to send knowledge insights analytics: #{e.message}")
      end
    end
  end
end
