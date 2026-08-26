# frozen_string_literal: true
FactoryBot.define do
	factory :delegations, class: Itil::Delegation do
		id { "" }
		user_id { 1 }
		delegatee_id { 1 }
		start_date { Time.zone.now.strftime("%d-%m-%Y %H:%M%P") }
		end_date { (Time.zone.now + 1.day).strftime("%d-%m-%Y %H:%M%P") }
		notes { Faker::Name.name }
	end
end
