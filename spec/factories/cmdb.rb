# frozen_string_literal: true
FactoryBot.define do
  factory :cmdb_contract, class: Cmdb::Contract do
    name { Faker::Lorem.characters(number: 30) }
    contract_id { Faker::Lorem.characters(number: 30) }
  end

  factory :cmdb_contract_type, class: Cmdb::ContractType do
    name { Faker::Lorem.characters(number: 30) }
    contract_type_id { rand(101..110) }
  end

  factory :cmdb_applications, class: 'Cmdb::Application' do
    name { Faker::Lorem.characters(number: 30) }
  end

  factory :cmdb_config_item, class: Cmdb::ConfigItem do
    name { (Faker::Lorem.characters(number: 30)).capitalize }
    description { (Faker::Lorem.characters(number: 30)).capitalize }
    impact { 1 }
    ci_type_id { 1 }
    after(:create) do |config_item|
      next if config_item.cmdb_ci_level_0_field.present?
      create(:cmdb_ci_level_0_fields, config_item_id: config_item.id)
    end
  end

  factory :cmdb_ci_level_0_fields, class: Cmdb::CiLevel_0Field do
  end

  factory :cmdb_request, class: Cmdb::Request do
  end

  factory :cmdb_component, class: Cmdb::Component do
    component_type { Asset::ComponentConstants::COMP_KEY_BY_TYPE.keys.sample }
  end

  factory :cmdb_expense, class: Cmdb::Expense do
    cost { rand(1..5000) }
    description { Faker::Lorem.paragraph(sentence_count: 3) }
    expense_date { Time.zone.today.strftime('%m/%d/%y') }
  end

  factory :cmdb_location, class: Cmdb::Location do
    name { Faker::Lorem.characters(number: 30) }
  end

  factory :cmdb_finance_depreciation, class: Cmdb::Finance::Depreciation do
    name { Faker::Lorem.characters(number: 30) }
    description { Faker::Lorem.sentence(word_count: 2) }
    depreciation_type { Cmdb::CmdbHelper::DEPRECIATION_TYPE.sample[2] }
    months { rand(1..5) * 12 }
  end

  factory :cmdb_relationship_type, class: Cmdb::RelationshipType do
    forward_relationship { Faker::Lorem.characters(number: 30) }
    backward_relationship { Faker::Lorem.characters(number: 30) }
    description { Faker::Lorem.sentence(word_count: 2) }
    is_default { 0 }
  end

  factory :ci_type, class: Cmdb::CiType do
    label { Faker::Lorem.characters(number: 30) }
    description { Faker::Lorem.sentence(word_count: 2) }
    is_default { 0 }
  end

  factory :ci_type_field, class: Cmdb::CiTypeField do
    label { Faker::Lorem.words(number: 2).join }
    description { Faker::Lorem.sentence(word_count: 2) }
    active { 1 }
    position { 1 }
    required { 1 }
    table_name { 'cmdb_ci_level_0_fields' }
    column_name { 'string_ci_01' }
    col_type { 'text' }
    deleted { 0 }
  end

  factory :cmdb_nested_field, class: Cmdb::NestedField do
    label { Faker::Lorem.words(number: 2).join }
    description { Faker::Lorem.sentence(word_count: 2) }
    table_name { 'cmdb_ci_level_0_fields' }
    column_name { 'string_ci_02' }
    deleted { 0 }
  end

  factory :cmdb_picklist_value, class: Cmdb::PicklistValue do
    pickable_type { 'Cmdb::CiTypeField' }
    value { Faker::Lorem.characters(number: 30) }
    position { 1 }
  end

  factory :application_source, class: Cmdb::ApplicationSource do
    value { 'API' }
    field_type { 2 }
    created_at { Time.zone.now }
    updated_at { Time.zone.now }
  end

  factory :application_user_source, class: Cmdb::ApplicationUserSource do
    value { 'Okta' }
    field_type { 3 }
    created_at { Time.zone.now }
    updated_at { Time.zone.now }
  end

  factory :ci_type_field_value, class: 'Cmdb::CiTypeFieldValues' do
    name { Faker::Lorem.characters(number: 10) }
    account_id { Account.current&.id || 1 }
    association :ci_type_field, factory: :ci_type_field
    state_id { rand(1..1000) }
    api_name { Faker::Lorem.unique.characters(number: 10) }
    is_default { false }
    deleted { false }
    position { 1 }
  end
end
