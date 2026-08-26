# frozen_string_literal: true

FactoryBot.define do
  factory :xla_policy, class: Policy::Ticket::XlaPolicy do
    name { Faker::Lorem.characters(number: 20) }
    description { 'XLA Policy Test' }
    position { rand(1..10) }
    module_type { :ticket }
    policy_type { :xla_policy }
    status { :published }
    active { true }
    is_default { false }
    deleted { false }
    account_id { Account.current&.id }
    workspace_id { Workspace.current&.display_id || Workspace.primary_workspace_display_id }
  end
end
