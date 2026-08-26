['employee_onboarding_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module OnboardingFormsHelper
include EmployeeOnboardingHelper
	def add_requester_group(account,requester)
		requester_group = FactoryBot.build(:itil_requester_group,:name =>Faker::Lorem.characters(number: 30),
													:description =>Faker::Lorem.paragraph,
													:account_id => account.id,
													:filter_data => {:match_type=>"all", :filters=>[{"name"=>"departments", "operator"=>"includes_any", "value"=>"4"},
														{"name"=>"reporting_manager_id", "operator"=>"includes_any", "value"=>["#{requester.id}"]}]})

		requester_group.save(validate: false)
		rg_mapping = FactoryBot.build(:itil_requester_group_mapping,:requester_id => requester.id,
														:account_id => account.id,
														:group_id => requester_group.id)
		rg_mapping.save(validate: false)
		requester_group
	end
end