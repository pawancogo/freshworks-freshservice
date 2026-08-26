require 'spec_helper'

RSpec.describe GroupsController do
	include GroupHelper
	include APIAuthHelper

	before do
		allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
		@now = (Time.now.to_f * 1000).to_i
		@user_1 = add_test_agent(@account)
		@test_group = create_group(@account, {name: "Spec Testing Grp Helper"})
		@calendar =  create_business_calendar('Grp business_calendar', @account)
	end

	before(:each) do
		request.host = @account.full_domain
		http_login(@agent)
	end

	describe 'Api spec' do
		it "should create a new Group" do
			post :create, params: { group: { name: "Spec Testing Grp - json", business_function: 'it', description: Faker::Lorem.paragraph, business_calendar: @calendar.id,
	        agent_list: "#{@agent.id}", ticket_assign_type: 1, assign_time: "1800", escalate_to: @user_1.id
	      }},
	      format: :json
			# result = parse_json(response)
			expect(response.status).to eq(302)
			# expect(response.location)to include('/admin/agent_groups')
			expect(response).to be_redirect
			 # group_attrs = APIHelper::GROUP_ATTRIBS
			 # group_attrs -= ["observer_notification"] unless Account.current.agent_assignability_enabled?
			 # group_attrs -= ["restricted"] unless Account.current.secret_groups_enabled?
			 # group_attrs -= ["approval_required"] unless Account.current.secret_groups_enabled?
			 # expect(result["group"].keys).to match_array(group_attrs)
			 # expect(result["group"]["agents"].first.keys).to match_array(APIHelper::AGENT_USER_ATTRIBS)
			 # @account.groups.find_by(name: "Spec Testing Grp - json").should_not be_nil
		end

		it "should update the group" do
			put :update, params: {
				id: @test_group.id,
				group: {name: "Updated: Spec Testing Grp #{@now}",
					business_function: 'it',
					description: Faker::Lorem.paragraph, business_calendar: @calendar.id,
					agent_list: "#{@agent.id} , #{@user_1.id}",
					ticket_assign_type: 0,
					assign_time: "2500", escalate_to: @agent.id
			},
		}, format: :json
		 # @test_group.reload
			# @test_group.name.should eql("Updated: Spec Testing Grp #{@now}")
			# @test_group.escalate_to.should eql(@agent.id)
			# @test_group.ticket_assign_type.should eql 0
			# agent_list = [ @agent.id, @user_1.id ]
			# agents_in_group = @test_group.agent_groups.map { |agent| agent.user_id }
			# (agent_list.sort == agents_in_group.sort).should be true
			expect(response.status).to eq(302)
			# expect(response.location)to include('/admin/agent_groups')
			expect(response).to be_redirect
		end

		it "should add new agents to the group" do
			put :update, params: {
				id: @test_group.id,
				group: {name: "Updated: Spec Testing Grp #{@now}",
					business_function: 'it',
					description: Faker::Lorem.paragraph, business_calendar: @calendar.id,
					agent_list: "#{@user_1.id}",
					ticket_assign_type: 0,
					assign_time: "2500", escalate_to: @agent.id
				},
			}, format: :json
			# @test_group.reload
			# @test_group.name.should eql("Updated: Spec Testing Grp #{@now}")
			# @test_group.escalate_to.should eql(@agent.id)
			# @test_group.ticket_assign_type.should eql 0
			# agent_list = [@user_1.id]
			# agents_in_group = @test_group.agent_groups.map { |agent| agent.user_id }
			# (agent_list.sort == agents_in_group.sort).should be true
			expect(response.status).to eq(302)
			# expect(response.location)to include('/admin/agent_groups')
			expect(response).to be_redirect
		end

		it "should go to the Groups index page" do
	    	@agent.agent_groups.create(group_id: @test_group.id)
			get :index, format: :json
			   # result = parse_json(response)
			   # expect(response.status).to eq(200)
			   # group_attrs = APIHelper::GROUP_ATTRIBS
			   # group_attrs -= ['observer_notification'] unless Account.current.agent_assignability_enabled?
			   # group_attrs -= ['restricted'] unless Account.current.secret_groups_enabled?
			   # group_attrs -= ['approval_required'] unless Account.current.secret_groups_enabled?
			   # expect(result.first['group'].keys).to match_array(group_attrs)
	    	# expect(result.select { |item| item['group']['id'] == @test_group.id }.first['group']['agents'].first.keys).to match_array(APIHelper::AGENT_USER_ATTRIBS)
	    	expect(response.status).to eq(302)
	    	expect(response).to be_redirect
			 # expect(response.location)to include('/admin/agent_groups')
		end

		it 'should delete a Group' do
	    	group = create_group(@account, { name: "Test Group #{Time.zone.now}" } )
			delete :destroy, params: { id: group.id }, format: 'json'
			expect(response.status).to eq(302)
			expect(response).to be_redirect
			 # expect(response.location)to include('/admin/agent_groups')
			 # @account.groups.find_by(id: group.id).should be_nil
		end
	end
end
