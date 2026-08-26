# frozen_string_literal: true
FactoryBot.define do
  factory :config_set, class: InstanceManagement::ConfigSet do
    # Unique per row: DB index + validate_name_uniqueness use (account_id, source_account_id,
    # target_account_id, workspace_id, operation_type, name). Faker::Lorem.word collides under load.
    sequence(:name) { |n| "config_set_#{n}" }
    description { Faker::Lorem.sentence }
    target_instance_id { |params| params[:target_instance_id] }
    account_id { |params| params[:account_id] || Account.current.id }
    status { |params| params[:status] || 'not_initiated' }
    operation_type { |params| params[:operation_type] || 'export_set' }
    created_by { |params| params[:created_by] || User.current&.id }
    updated_by { |params| params[:updated_by] || User.current&.id }
    created_at { Time.zone.now }
    updated_at { Time.zone.now }
  end

  factory :config_set_with_items, class: InstanceManagement::ConfigSet, parent: :config_set do
    after(:create) do |config_set|
      # entity_api_name must be unique per (account, config_set, workspace, module); Faker::Lorem.word collides.
      3.times do |i|
        create(:config_set_item,
          config_set_id: config_set.id,
          module_type: :AgentConfiguration,
          workspace_api_name: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
          entity_api_name: "config_set_with_items_entity_#{config_set.id}_#{i}")
      end
    end
  end
end
