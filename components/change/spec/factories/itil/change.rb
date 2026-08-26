# frozen_string_literal: true
FactoryBot.define do
	factory :itil_change, class: Itil::Change do
		status { 1 }
		deleted { 0 }
		priority { 1 }
		subject { Faker::Lorem.sentence(word_count: 3) }
		risk { 1 }
		change_type { 1 }
	end

  factory :itil_change_review, class: Itil::ChangeReview do
    description { (Faker::Lorem.words(number: 3).join(" ")) }
  end

  factory :change_with_all_req_custom_fields, parent: :itil_change do
  end

  factory :change_with_all_custom_fields, parent: :itil_change do
  end
end
