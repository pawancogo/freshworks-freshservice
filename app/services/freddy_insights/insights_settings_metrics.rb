# frozen_string_literal: true
module FreddyInsights
  class InsightsSettingsMetrics
    def self.log_insights_permission(user_id, states)
      VirtualAgent::Metrics.new(
        type: :insights_settings,
        params: build_event_data(user_id, states),
        source: :freshservice
      ).call
    end

    private

    def self.build_event_data(user_id, states)
      {
        event_type: :insights_settings,
        user_id: user_id,
        has_view_freddy_insights: states[:has_ai_insights],
        has_manage_tickets_report: states[:has_analytics_manage]
      }.compact
    end
  end
end
