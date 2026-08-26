# frozen_string_literal: true
FactoryBot.define do
  factory :itil_business_object, class: Itil::BusinessObject do
    lego_entity_id { Faker::Number.number(digits: 5) }
    title { Faker::Lorem.words(number: 1).join }
    description { Faker::Lorem.words(number: 10).join(' ') }
    last_updated_user_id { Faker::Number.number(digits: 3) }
  end
end
