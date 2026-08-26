# frozen_string_literal: true

module Ams
  module AlertsHelper

    def alert_index_body(alert)
      {
        "alerts" => [alert],
        "meta" => {
                    "current": 1,
                    "next": nil,
                    "prev": nil,
                    "last": 1,
                    "total_count": 1
                  }
      }
    end

    def sample_alert
      {
        "id" => rand(1..10),
        "description" => Faker::Name.name,
        "hostname" => Faker::Name.name,
        "resource" => Faker::Name.name,
        "mo_name" => Faker::Name.name,
        "alert_group_key" => Faker::Name.name,
        "severity" => alert_severity.sample,
        "state" => alert_state.sample,
        "status" => alert_status.sample,
        "message" => Faker::Name.name,
        "acknowledged_by" => rand(1..100),
        "metric_name" => Faker::Name.name,
        "metric_value" => "#{rand(1..100)}",
        "node" => Faker::Name.name,
        "additional_info" => { custom_attribute1: Faker::Lorem.word, custom_attribute2: Faker::Lorem.word, custom_attribute3: Faker::Lorem.word },
        "updated_by" => Faker::Name.name,
        "tags" => [Faker::Name.name, Faker::Name.name],
        "created_at" => Time.zone.now.utc.to_s,
        "occurrence_time" => Time.zone.now.utc.to_s,
        "recent_severity_count" => 1,
        "incident_id" => rand(1..100),
        "workspace_id" => rand(1..100),
        "asset_id" => rand(1..100)
      }
    end

    def sample_primary_alert
      sample_alert.tap do |hsh|
        hsh["severity"] = Constants::ALERT_SEVERITY.values.sample
      end
    end

    def alert_index_data(alert_data = nil)
      alert_data ||= sample_alert
      alert = OpenStruct.new
      alert.body = alert_index_body(alert_data).to_json
      alert
    end

    def alert_show_data(alert_data = nil)
      alert_data ||= sample_alert
      alert = OpenStruct.new
      alert.body = { "alert" => alert_data }.to_json
      alert
    end

    def filter_params(condition, value)
      {
        filter: [ { condition: condition, operator: 'is_in', value: value } ] .to_json,
        order_by: "updated_at",
        order_type: "desc",
        page: "1",
        per_page: "30"
      }
    end

    def alert_severity
      Constants::ALERT_SEVERITY.keys.map!(&:to_s)
    end

    def alert_state
      Constants::ALERT_STATE.values
    end

    def alert_status
      Constants::ALERT_STATE.keys.map!(&:to_s)
    end

    def alert_attributes_for_wf
      Alert::ALERT_ATTRS
    end

    def parse_alert(data)
      JSON.parse(data.body)["alerts"].first
    end

    def search_params(context, val)
      { context: context, term: val }
    end

    def search_result(val)
      result = OpenStruct.new
      result.body = {"results" => [val]}.to_json
      result
    end

    def empty_search_result
      result = OpenStruct.new
      result.body = {"results" => []}.to_json
      result
    end

    def alert_logs(alert)
      alert_log = OpenStruct.new
      log1 = log2 = alert
      sev = []
      sev << log1["severity"]
      log2["severity"] = (alert_severity - sev).sample
      alert_log.body = { "logs" => [log1, log2]}.to_json
      alert_log
    end

    def alert_activities(alert)
      alert_activities = OpenStruct.new
      alert_activities.body = {
        "activities" => [
          alert_create_activity,
          alert_note_create_activity,
          alert_note_update_activity
        ]
      }.to_json
      alert_activities
    end

    def alert_create_activity
      {
        "type" => "alert_create",
        "actor" => {
          "name" => "System",
          "id" => 0,
          "type" => 0
        },
        "timestamp" => 1616145587465,
        "child_actions" => [],
        "status" => "open",
        "changes" => {
          "status" => [
            { "id" => 0, "name" => nil },
            { "id" => 1, "name" => "open" }
          ]
        },
        "meta_info" => {}
      }
    end

    def alert_note_create_activity
      {
        "type" => "alert_note_create",
        "actor" => {
          "name" => "vimalkumar",
          "id" => 12312,
          "type" => 1
        },
        "timestamp" => 1616159954463,
        "child_actions" => [],
        "changes" => {},
        "meta_info" => {
          "alert_note" => { "id" => 10 }
        }
      }
    end

    def alert_note_update_activity
      {
        "type" => "alert_note_update",
        "actor" => {
          "name" => "vimalviyu",
          "id" => 12313,
          "type" => 1
        },
        "timestamp" => 1616159968456,
        "child_actions" => [],
        "changes" => {},
        "meta_info" => {
          "alert_note" => { "id" => 10 }
        }
      }
    end

    def ticket_params(req_id,priority)
      {"subject" => Faker::Name.name,
        "description" => Faker::Lorem.paragraph,
        "status" => rand(1..4),
        "priority" => priority,
        "requester_id" => req_id,
        "alert_ids" => [rand(1..5).to_s]}
    end

    def failed_ids
      result = OpenStruct.new
      result.body = {"failed_alert_ids" => [rand(1..10)]}.to_json
      result
    end
  end
end
