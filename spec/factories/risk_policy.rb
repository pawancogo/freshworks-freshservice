# frozen_string_literal: true

FactoryBot.define do
  factory :risk_policy, class: Policy::Change::RiskPolicy do
    name { Faker::Lorem.characters(number: 20) }
    description { 'Risk Policy Test' }
    position { rand(1..10) }
    module_type { :change }
    policy_type { :risk_policy }
    status { :published }
    active { true }
    is_default { false }
    deleted { false }
    account_id { Account.current&.id }
    workspace_id { Workspace.current&.display_id || Workspace.primary_workspace_display_id }
  end
end
