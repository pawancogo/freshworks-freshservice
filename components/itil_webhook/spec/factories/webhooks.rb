# frozen_string_literal: true

FactoryBot.define do
  factory :webhook, class: ItilWebhook::Webhook do
    subscription_url { 'https://test.com' }
    webhook_id { Faker::Number.number(digits: 4) }
    dispatcher_rule_mapping_id { Faker::Number.number(digits: 4) }
    secret { Faker::Lorem.characters(number: 10) }
    workspace_id { Workspace.current.id }
    account_id { Account.current.id }
    created_by { User.current.id }
    payload_subtype { nil }
  end
end
