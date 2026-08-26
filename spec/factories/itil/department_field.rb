# frozen_string_literal: true
FactoryBot.define do
  factory :department_field, class: 'Itil::DepartmentField' do
    name { Faker::Lorem.characters(number: 30) }
    description { Faker::Lorem.sentence }
    column_name { 'cf_str_1' }
    custom { true }
    type { DepartmentFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[:custom_dropdown] }
  end
end
