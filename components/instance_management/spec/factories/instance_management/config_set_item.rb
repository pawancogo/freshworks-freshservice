# frozen_string_literal: true
FactoryBot.define do
  factory :config_set_item, class: InstanceManagement::ConfigSetItem do
    # Define attributes for the config_set_item factory
    config_set_id { |params| params[:config_set_id] || Faker::Number.number(digits: 4) }
    entity_id { |params| params[:entity_id] || Faker::Number.number(digits: 4) }
    entity_type { |params| params[:entity_type] || Faker::Lorem.word }
    entity_api_name { |params| params[:entity_api_name] || Faker::Lorem.word }
    module_type { |params| params[:module_type] || Faker::Lorem.word }
    title { |params| params[:title] || Faker::Lorem.word }
    workspace_api_name { |params| params[:workspace_api_name] || :global }
    action_type { |params| params[:action_type] || :updation }
    validation_message { |params| params[:validation_message] || Faker::Lorem.sentence }
    dependency { |params| params[:dependency] || 0 }
    status { |params| params[:status] }
    account_id { |params| params[:account_id] || Account.current.id }
    created_by { |params| params[:created_by] || User.current&.id }
    updated_by { |params| params[:updated_by] || User.current&.id }
    created_at { Time.zone.now }
    updated_at { Time.zone.now }
  end
end
