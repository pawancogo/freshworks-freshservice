# frozen_string_literal: true
FactoryBot.define do
	factory :itil_cab, class: Itil::Cab do
		name { Faker::Lorem.words(number: 1).join }
		description { Faker::Lorem.words(number: 10).join(" ") }
	end

	factory :itil_cab_agenda, class:  Itil::CabAgenda do
		comments { Faker::Lorem.words(number: 5).join }
	end
end
