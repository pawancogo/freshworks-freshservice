# frozen_string_literal: true

FactoryBot.define do
  factory :skillset, class: 'SkillCore::Skillset' do
    name { Faker::Lorem.characters(number: 30) }
    # api_name { "skillset_#{Faker::Lorem.characters(number: 10)}" }
    description { Faker::Lorem.sentence }
    status { SkillCore::Skillsets::Constants::STATUS[:published] }
    state { SkillCore::Skillsets::Constants::STATE[:active] }
    is_latest_version { true }
    account_id { Account.current&.id }
    workspace_id { Workspace.current&.display_id }

    trait :draft do
      status { SkillCore::Skillsets::Constants::STATUS[:draft] }
    end

    trait :archived do
      state { SkillCore::Skillsets::Constants::STATE[:archived] }
    end

    trait :deleted do
      state { SkillCore::Skillsets::Constants::STATE[:deleted] }
    end

    trait :default do
      default { true }
    end
  end
end
