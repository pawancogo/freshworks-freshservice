# frozen_string_literal: true

module Ams
  module SourcesHelper

    def sources_data
      source = OpenStruct.new
      source.body = {
        'sources': [
          {
            'id': rand(1..10),
            'name': Faker::Name.name,
            'description': Faker::Lorem.paragraph,
            'position': 1,
            'payload': {
              "caption": "WM198FSUSAC0234",
              "alert_name": "Node WM198FSUSAC0234 is Critical",
              "node_name": "WM198FSUSAC0234",
              "cpu_load": "78%",
              "avg_response_time": "137 ms",
              "alert_message": "Response time (High) > 0.5 sec for last 5 minuteses",
              "alert_description": "Response time of node WM198FSUSAC0234 is more than the SLA.",
              "severity": "critical",
              "tags": %w[fs prod us active],
              "downtime": "2020-07-07T13:25:42Z",
              "alert_triggered_time": "2020-07-07T13:26:10Z",
              "system_up_time": "2020-07-07T13:19:42Z",
              "memory_available": "2048 MB",
              "alert_object_id": "4526",
              "alert_id": "AAT:1",
              "response_time": "1200 ms",
              "alert_details_url": "http://ath-solarwinds:8787/Orion/NetPerfMon/ActiveAlertDetails.aspx?NetObject=AAT:1",
              "acknowledge_url": "http://ath-solarwinds:8787/api/activealerts/acknowledgealerts/NetObject=AAT:1",
              "alert_trigger_count": "3",
              "alert_last_edit": "2020-04-23T18:49:03Z",
              "object_type": "Nodes.Stats.ResponseTime",
              "responders": "Teddy,James,Matt"
            },
            'payload_mappings': {
              "resource": "caption",
              "metric_name": "object_type",
              "node": "node_name",
              "message": "alert_message",
              "description": "alert_description",
              "metric_value": "avg_response_time",
              "severity": "event_severity",
              "additional_info": nil,
              "tags": nil,
              "occurrence_time": "alert_triggered_time"
            },
            'severity_mappings': {
              'critical': %w[shutdown down unreachable critical],
              'error': [
                'dormant',
                'unplugged',
                'misconfigured',
                'could not poll',
                'inactive',
                'expired',
                'disabled',
                'not running'
              ],
              'warning': [
                'unmanaged',
                'unknown',
                'warning',
                'unconfirmed',
                'not present'
              ],
              'ok': ['up', 'active']
            },
            'meta': { 'auth_type': 'header' }
          }
        ]
      }.to_json
      source
    end

    def parse_source(data)
      JSON.parse(data.body)["sources"].first
    end

    def source_create_data
      {
        'name': Faker::Name.name,
        'description': Faker::Lorem.paragraph,
        'position': rand(1..10)
      }
    end
  end
end
