# frozen_string_literal: true

module Ams
  module AlertIntelligenceHelper
    def alert_intelligence_data(enabled: false)
      config = OpenStruct.new
      config.body = {
        'alert_intelligence':
          {
            'enabled': enabled,
            'freddy': true
          }
      }.to_json
      config
    end

    def freddy_insights_data
      insights = OpenStruct.new
      insights.body = {
        'account_id' => @account.id,
        'alert_grouping_metric' =>
          {
            'alert_grouping_enabled' => true,
            'start_date' => (Time.zone.now - 2.months).iso8601,
            'end_date' => Time.zone.now.iso8601,
            'total_alert_logs' => rand(1000),
            'total_alerts' => rand(1000),
            'related_alerts' => rand(1000),
            'related_alerts_ratio' => rand.to_f,
            'incidents_without_ag' => rand(1000),
            'incidents_with_ag' => rand(1000),
            'incidents_avoided_ratio' => 0.76
          }
      }.to_json
      insights
    end

    def parse_data(data)
      JSON.parse(data.body)['alert_intelligence']
    end
  end
end
