# frozen_string_literal: true
FactoryBot.define do
  factory :va_rule, class: VaRule do
    name { "Test Rule" }
    description { "Testing" }
    match_type { "all" }
    active { true }
    workspace_id { Workspace.primary_workspace_display_id }
    action_data { [{ name: "priority", value: "3" }, { name: "status", value: "3" }] }
  end

  factory :scn_automation, class: ScenarioAutomation do |_v|
    name { "Test Rule" }
    description { "Testing" }
    match_type { "all" }
    active { true }
    workspace_id { Workspace.primary_workspace_display_id }
    action_data { [{ name: "priority", value: "3" }, { name: "status", value: "3" }] }
  end
end
