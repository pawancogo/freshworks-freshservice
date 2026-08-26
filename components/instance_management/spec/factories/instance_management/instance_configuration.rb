# frozen_string_literal: true
FactoryBot.define do
  factory :instance_configuration, class: InstanceManagement::InstanceConfiguration do
    # Define attributes for the instance_configuration factory
    account_id { |params| params[:account_id] || Account.current.id }
    entity_id { |params| params[:entity_id] || Faker::Number.number(digits: 4) }
    entity_type { |params| params[:entity_type] || :User }
    entity_api_name { |params| params[:entity_api_name] || Faker::Lorem.word }
    module_type { |params| params[:module_type] || :UserConfiguration }
    title { |params| params[:title] || Faker::Lorem.word }
    workspace_api_name { |params| params[:workspace_api_name] || :global }
    created_by { |params| params[:created_by] || User.current&.id }
    updated_by { |params| params[:updated_by] || User.current&.id }
    created_at { Time.zone.now }
    updated_at { Time.zone.now }
    visible { |params| params[:visible] || true }
  end
end
