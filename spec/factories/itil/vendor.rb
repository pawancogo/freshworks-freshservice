# frozen_string_literal: true
FactoryBot.define do
	factory :itil_vendor, class: 'Itil::Vendor' do
		name { Faker::Lorem.characters(number: 30) }
	end
end
