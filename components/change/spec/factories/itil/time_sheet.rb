# frozen_string_literal: true
FactoryBot.define do
	factory :itil_time_sheet, class: 'Itil::TimeSheet' do
		start_time { Time.zone.now }
		time_spent { 0 }
		timer_running { false }
		billable { false }
		note { Faker::Lorem.sentence(word_count: 3) }
		executed_at { Time.zone.now }
	end
end
