# frozen_string_literal: true

module Ams
  module IntegrationsHelper
    def integrations_data
      integration = OpenStruct.new
      integration.body = {
        'integrations': [
          {
            'id': rand(1..10),
            'name': Faker::Name.name,
            'description': Faker::Lorem.paragraph,
            'source_id': rand(1..10),
            'alert_profile_id': rand(1..10),
            'state': rand(0..2),
            'workspace_id': rand(1..25),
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
              "additional_info": %w[custom_attribute_1 custom_attribute_2 custom_attribute_3],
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
              'ok': %w[up active]
            },
            'meta': { 'auth_type': 'header' }
          }
        ]
      }.to_json
      integration
    end

    # to remove once post migration is completed for email_regex PR.
    def integration_data_with_hash
      integration_first = parse_integration(integrations_data)
      integration_first['payload_mappings'] = {
        "resource": { "source": 'caption'},
        "metric_name": { "source": 'object_type'},
        "node": { "source": 'node_name'},
        "message": { "source": 'alert_message'},
        "description": { "source": 'alert_description'},
        "metric_value": { "source": 'avg_response_time'},
        "severity": { "source": 'event_severity'},
        "additional_info": [
          { "source": 'custom_attribute_1'},
          { "source": 'custom_attribute_2'},
          { "source": 'custom_attribute_3'},
        ],
        "tags": nil,
        "occurrence_time": { "source": 'alert_triggered_time'}
      }
      integration = OpenStruct.new
      integration.body = { 'integration' => integration_first}.to_json
      integration
    end

    def parse_integration(data)
      JSON.parse(data.body)['integration'] || JSON.parse(data.body)['integrations'].first
    end

    # to remove once post migration is completed for email_regex PR.
    def payload_mappings_to_string(integration)
      payload_mappings = integration['payload_mappings']
      payload_mappings.each do |alert_attr, attr_path|
        next if attr_path.is_a?(String) || attr_path.blank?

        if %w(tags additional_info).include? alert_attr
          attr_path.each_with_index do |element, index|
            next if attr_path[index].is_a?(String)

            payload_mappings[alert_attr][index] = element['source']
          end
        else
          payload_mappings[alert_attr] = attr_path['source']
        end
      end
      integration['payload_mappings'] = payload_mappings
      integration
    end

    def integration_data
      integration = OpenStruct.new
      integration.body = { 'integration' => parse_integration(integrations_data) }.to_json
      integration
    end

    def regex_validate_data
      regex = OpenStruct.new
      regex.body = {
        valid: true,
        named_groups: [],
        capture_groups: 2
      }.to_json
      regex
    end

    def ams_reponse_unauthorized
      {
        'errors': 'Unauthorized'
      }
    end

    def parse_regex_validate(data)
      JSON.parse(data.body)
    end

    def regex_validate_data
      regex = OpenStruct.new
      regex.body = {
        valid: true,
        named_groups: [],
        capture_groups: 2
      }.to_json
      regex
    end

    def ams_reponse_unauthorized
      {
        'errors': 'Unauthorized'
      }
    end

    def parse_regex_validate(data)
      JSON.parse(data.body)
    end

    def update_data(id)
      {
        'id': id,
        'name': Faker::Name.name,
        'description': Faker::Lorem.paragraph,
        'state': rand(0..2).to_s,
        'alert_profile_id': rand(1..10).to_s,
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
        }
      }
    end

    def reorder_data(id)
      {
        'id': id ,
        'reorder_list': {
          rand(1..3).to_s => rand(7..9),
          rand(4..6).to_s => (1..3),
          rand(7..9).to_s => rand(4..6)
        }
      }
    end

    def integration_create_data
      {
        'name': Faker::Name.name,
        'source_id': rand(1..10),
        'alert_profile_id': rand(1..10),
        'description': Faker::Lorem.paragraph,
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
        }
      }
    end

    def integration_asset_mappings
      response = OpenStruct.new
      response.body = {
        "assets": 2.times.each_with_object([]) do |_val, arr|
          arr << {
            "asset_id": Faker::Number.number(digits: 6),
            "asset_ref_id": Faker::Number.number(digits: 6)
          }
        end
      }.to_json
      response
    end
  end
end
