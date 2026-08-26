# frozen_string_literal: true
FactoryBot.define do
	factory :itil_va_rule, class: Itil::VaRule do
		name { (Faker::Lorem.characters(number: 30)).capitalize }
		description { (Faker::Lorem.characters(number: 30)).capitalize }
		match_type { "all" }
		active { true }
		action_data { [{name: "priority", value: "3"}, {name: "status", value: "3"}] }
		position { 1 }
	end
end
