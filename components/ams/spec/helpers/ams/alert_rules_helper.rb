# frozen_string_literal: true

module Ams
  module AlertRulesHelper
    def alert_rules_data
      construct_alert_rule_response({"alert_rules" => [alert_rule_payload["alert_rule"]]})
    end

    def alert_rules_data_without_action
      construct_alert_rule_response({"alert_rules" => [alert_rule_payload_without_action["alert_rule"]]})
    end

    def construct_alert_rule_response(payload)
      rule = OpenStruct.new
      rule.body = payload.to_json
      rule
    end

    def alert_rule_payload
      {
        "alert_rule" => {
          "id" => rand(1..10),
          "name" => Faker::Name.name,
          "description" => Faker::Lorem.paragraph,
          "incident_create_rule" => [
            {"value" => [Faker::Name.name], "operator" => "contains", "property" => "hostname"}
          ],
          "active" => true,
          "actions" => {
            "group_id" => rand(1..3),
            "tags" => [Faker::Name.name],
            "note" => Faker::Lorem.paragraph,
            "mark_as_resolved" => %w(true false).sample,
            "subject" => Faker::Lorem.paragraph,
            "department_id" => rand(1..3),
            "impact_id" => rand(1..3),
            "status_id" => rand(1..3),
            "urgency_id" => rand(1..3),
            "priority_id" => rand(1..3),
            "category" => Faker::Lorem.word,
            "sub_category" => Faker::Lorem.word,
            "item_category" => Faker::Lorem.word
          }
        }
      }
    end

    def alert_rule_payload_without_action
      {
        "alert_rule" => {
          "id" => rand(1..10),
          "name" => Faker::Name.name,
          "description" => Faker::Lorem.paragraph,
          "incident_create_rule" => [
            {"value" => [Faker::Name.name], "operator" => "contains", "property" => "hostname"}
          ],
          "active" => true,
        }
      }
    end

    def parse_rule(data)
      result = JSON.parse(data.body)
      result["alert_rule"] || result["alert_rules"].first
    end

    def update_data(id)
      {"id" => id,
       "incident_create_rule" => [
            {"value" => [Faker::Name.name], "operator" => "contains", "property" => "hostname"},
        ], "actions" => {"group_id" => rand(1..3),
                       "tags" => [Faker::Name.name],
                       "note" => Faker::Lorem.paragraph,
                       "mark_as_resolved" => %w(true false).sample,
                       "subject" => Faker::Lorem.paragraph,
                       "department_id" => rand(1..3),
                       "impact_id" => rand(1..3),
                       "status_id" => rand(1..3),
                       "urgency_id" => rand(1..3),
                       "priority_id" => rand(1..3),
                       "category" => Faker::Lorem.word,
                       "sub_category" => Faker::Lorem.word,
                       "item_category" => Faker::Lorem.word}}
    end

    def reorder_data(id)
      { "id" => id ,
        "reorder_list" => {rand(1..3).to_s => rand(7..9), rand(4..6).to_s => (1..3), rand(7..9).to_s => rand(4..6)}}
    end

    def alert_rule_create_data
      {"name" => Faker::Name.name,
        "description" => Faker::Lorem.paragraph,
        "incident_create_rule" => [
            {"value" => [Faker::Name.name], "operator" => "contains", "property" => "hostname"},
        ],
        "actions" => {"note" => Faker::Lorem.paragraph, "tags" => [Faker::Name.name], "group_id" => nil}
      }
    end
  end
end
