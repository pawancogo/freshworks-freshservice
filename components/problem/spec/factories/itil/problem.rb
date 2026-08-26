# frozen_string_literal: true
FactoryBot.define do
  factory :itil_problem, class: Itil::Problem do
    status { 2 }
    deleted { 0 }
    priority { 1 }
    subject { Faker::Lorem.sentence(word_count: 3) }
    created_at { Time.zone.now }
  end

  factory :problem_with_all_req_custom_fields, parent: :itil_problem do
  end

  factory :problem_with_all_custom_fields, parent: :itil_problem do
  end
end
