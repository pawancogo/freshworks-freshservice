# frozen_string_literal: true
FactoryBot.define do
  factory :assignment_policy, class: IntelligentAssignment::Policy do
    name { Faker::Lorem.characters(number: 30) }
    description { 'Assignment Policy Test' }
    position { rand(1..4) }
    data { { availability_config:{ availability: true, load_score: 70, skill_score: 30 }, conditions: { all: [{ name: 'priority', value: '4', operator: 'is', evaluate_on: 'ticket' }] } } }
    module_type { 'ticket' }
  end
end
