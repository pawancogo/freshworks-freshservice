# frozen_string_literal: true
FactoryBot.define do
  factory :business_rule, class: BusinessRule do |_rule|
    name { Faker::Lorem.sentence(word_count: 3) }
    description { Faker::Lorem.sentence(word_count: 3) }
    state { 3 }
    form_type { 3 }
    user_type { 3 }
    rule_type { 3 }
    position { 1 }
    module_type { 1 }
    item_id { nil }
    rule_data {}
    workspace_id { 2 }
  end
end
