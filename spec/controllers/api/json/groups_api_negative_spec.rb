require 'spec_helper'

RSpec.describe GroupsController do
	include GroupHelper
	include APIAuthHelper

	before(:each) do
		request.host = @account.full_domain
		http_login(@agent)
	end

	before_all do
		@test_group = create_group(@account, {name: "Spec Testing Grp Helper"})
		@calendar = FactoryBot.build(:business_calendars, name: "Grp business_calendar", description: Faker::Lorem.sentence(word_count: 2), account_id: @account.id)
		@calendar.save(validate: false)
	end

	describe 'Api negative spec' do
		it "should not create a Group without the name" do
			post :create, params: { group: { name: "", business_function: 'it', description: Faker::Lorem.paragraph, business_calendar: @calendar.id,
										agent_list: "#{@agent.id}", ticket_assign_type: 1, assign_time: "1800", escalate_to: @agent.id
										}}, format: :json
			 # name_blank?(response).should be true
		end

		it "should not update the Group without a name" do
			description = Faker::Lorem.paragraph
			put :update, params: {
				id: @test_group.id,
				group: {name: "",
					business_function: 'it',
					description: description,
					business_calendar: @calendar.id,
					agent_list: "#{@agent.id}",
					ticket_assign_type: 0,
					assign_time: "2500",
					escalate_to: @agent.id
				},
			}, format: :json
			# name_blank?(response).should be true
			@test_group.reload
			@test_group.name.should eql("Spec Testing Grp Helper")
			@test_group.name.should_not eql ""
			@test_group.description.should_not eql(description)
		end
	end

	def name_blank?(response)
		json = parse_json(response)
		json["errors"].join(" ").should =~ /Name can't be blank/
	end
end
