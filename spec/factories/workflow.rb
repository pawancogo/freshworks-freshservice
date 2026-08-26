# frozen_string_literal: true
FactoryBot.define do
	factory :workflow, class: Workflow::WfBase do
	    name { (Faker::Lorem.characters(number: 30)).capitalize }
	    description { (Faker::Lorem.characters(number: 30)).capitalize }
	end
end
