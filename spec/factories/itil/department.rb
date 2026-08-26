# frozen_string_literal: true
FactoryBot.define do
	factory :itil_department, class: 'Itil::Department' do
		name { Faker::Lorem.characters(number: 30) }
		description { Faker::Lorem.words(number: 10).join("") }
	end

	factory :ws_department, parent: :itil_department do
		workspace_id { Workspace.current.display_id }
	end
end
