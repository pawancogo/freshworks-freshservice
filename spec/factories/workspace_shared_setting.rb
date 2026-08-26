# frozen_string_literal: true

FactoryBot.define do
  factory :workspace_shared_setting, class: 'WorkspaceSharedSetting' do
    workspace_id { Workspace.current.display_id }
    setting_type_id { WorkspaceSharedSetting.const_get(:SETTING_TYPE_MAP).key(Helpdesk::SlaPolicy) }
    setting_id { Faker::Number.number(digits: 2) }
    created_by { Faker::Number.number(digits: 5) }
    created_at { Time.zone.now }
    updated_at { Time.zone.now }

    trait :portal_setting do
      setting_type_id { WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal] }
    end
  end
end
