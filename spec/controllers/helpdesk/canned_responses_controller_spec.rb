require 'spec_helper'

describe Helpdesk::CannedResponsesController do
	include TicketHelper
	include CannedResponsesHelper
	include WorkspaceHelper
	include ControllerTestHelper
	include ClientHelper

	setup :activate_authlogic

		before_all do
			Admin::CannedResponses::Response.destroy_all
			@now = (Time.now.to_f*1000).to_i
			@test_response_1 = create_response( {:title => "Recent Canned_Responses",:content_html => Faker::Lorem.paragraph,
				:visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]} )
			@test_response_2 = create_response( {:title => "Recent Canned_Responses Hepler #{@now}",:content_html => Faker::Lorem.paragraph,
				:visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]} )
			@test_response_3 = create_response( {:title => "Recent Canned_Responses Only_me #{@now}",:content_html => "CONTENT: Canned_Responses Only_me #{@now}",
				:visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]} )
		end

		before(:each) do
			log_in(@agent)
		end

		it "should get canned response with recent ids" do
			allow_any_instance_of(Helpdesk::CannedResponsesController).to receive(:accessible_from_es).and_return(nil)
			ticket = create_ticket({:status => 2})
			get :index, params: { id: ticket.display_id, recent_ids: "#{@test_response_1.id}" }, format: 'json'
			result = JSON.parse(response.body)
			assert_equal result['recents'].length, 1
			assert_equal result['recents'][0]['id'], @test_response_1.id
			assert_equal result['ca_responses']['1'].length, 2
			assert_equal result['ca_responses']['1'][0]['id'], @test_response_1.id
			assert_equal result['ca_responses']['1'][1]['id'], @test_response_3.id
		end

		it "should search the canned responses when format is json" do
			allow_any_instance_of(Helpdesk::CannedResponsesController).to receive(:accessible_from_es).and_return(nil)
			get :search, params: { search_string: "Recent" }, format: 'json'
			result = JSON.parse(response.body)
			assert_equal result.length, 2
			assert_equal result[0]['title'], @test_response_1.title
			assert_equal result[1]['title'], @test_response_3.title
		end

		it "should view the canned responses" do
			ticket = create_ticket({:status => 2})
			post :show, params: { :ca_resp_id => @test_response_3.id, :id => ticket.display_id, :position => 1 }
			response.body.should =~ /CONTENT: Canned_Responses Only_me #{@now}/
			response.body.should_not =~ /#{@test_response_1.content_html}/
   		end

		it "should view the canned responses with tkt_cr params" do
			post :show, params: { tkt_cr: ["dummy"], ca_resp_id: @test_response_3.id, id: nil, position: 1 }
			response.body.should =~ /CONTENT: Canned_Responses Only_me #{@now}/
			response.body.should_not =~ /#{@test_response_1.content_html}/
		end

		it "should view the canned responses" do
			post :show, params: { :ca_resp_id => @test_response_3.id }
			response.body.should =~ /CONTENT: Canned_Responses Only_me #{@now}/
			response.body.should_not =~ /#{@test_response_1.content_html}/
		end

		it "should view the canned responses for multiple tickets" do
			ticket1 = create_ticket({'status' => 2})
			ticket2 = create_ticket({'status' => 2})
			post :show, params: { 'ca_resp_id' => @test_response_3.id, 'ticket_ids' => "[#{ticket1.id}, #{ticket2.id}]" }
			response.body.should =~ /CONTENT: Canned_Responses Only_me #{@now}/
			response.body.should_not =~ /#{@test_response_1.content_html}/
		end

		describe 'ESM scenarios' do
			before_all do
				@global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
				@primary_ws = Workspace.primary_workspace
			end

			before(:each) do
        allow_any_instance_of(Helpdesk::CannedResponsesController).to receive(:allowed_to_access?).and_return(true)
      end

			it "should go to the index page" do

				ca_folder = Account.current.canned_response_folders.last
				ca_folder.workspace_id = @primary_ws.display_id
				ca_folder.save
				ca_folder.canned_responses.each do |cr|
					cr.workspace_id = @primary_ws.display_id
					cr.save
				end
				get :index , format: :json
				resp = JSON.parse(response.body)
				expect(resp.key?('workspace_data')).to be_eql(true)
			end
		end

	end

	describe Helpdesk::CannedResponsesController, 'MSP Client ACL Access Control', account_mode: :msp do
		include GroupHelper
		include AccountHelper
		include RolesHelper
		include ClientHelper
		include TicketHelper
		include CannedResponsesHelper

		setup :activate_authlogic

		before(:each) do
		  workspace_form_setup(@account)
		  @account.enable_msp_client_acl!
		end

		after(:each) do
		  @account.clear_msp_client_acl!
		end

		let(:client1) { create_client }
		let(:client2) { create_client }
		let(:client3) { create_client }

		let(:agent_role) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data], privilege_list: %w[manage_tickets] }) }
		let(:admin_role) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data], privilege_list: %w[manage_tickets manage_canned_responses] }) }

		# Agent with access to client1 and client2
		let!(:agent_with_access) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [ { role_id: agent_role.id, workspace_id: client1.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }, { role_id: agent_role.id, workspace_id: client2.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] } ] }) }
		# Agent with access only to client3
		let!(:restricted_agent) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [ { role_id: agent_role.id, workspace_id: client3.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] } ] }) }
		# Admin agent with manage_canned_responses privilege
		let!(:admin_agent) { add_agent(@account, { role: admin_role.id, user_roles_attributes: [ { role_id: admin_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] } ] }) }
		let(:ticket) { create_ticket({ workspace_id: client1.display_id, responder_id: agent_with_access.id }) }

		def create_folder_for_workspace(workspace_id)
		  folder = create_cr_folder({ name: Faker::Name.name, workspace_id: workspace_id })
		  folder
		end

		let(:client1_folder) { create_folder_for_workspace(client1.display_id) }
		let(:accessible_response) do
		  response = create_response({
			title: Faker::Name.name,
			content_html: Faker::Lorem.paragraph,
			visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
			folder_id: client1_folder.id,
			workspace_id: client1.display_id
		  })
		  response.reload
		  response.association(:folder).load_target
		  response
		end

		let(:admin_role_with_view_tickets) { create_role({ privilege_list: %w[manage_canned_responses view_tickets manage_tickets] }) }
		let(:admin_agent_with_manage) { add_test_agent(@account, { role: admin_role_with_view_tickets.id }) }
		let(:group) do
		  grp = create_group(@account, { workspace_id: client1.display_id })
		  agent_with_access.agent_groups.create!(group_id: grp.id, account_id: @account.id, observer: false)
		  grp
		end
		let(:shared_response) do
		  # Admin creates shared response for specific group
		  log_in(admin_agent_with_manage)
		  admin_agent_with_manage.make_current
		  response = create_response({
			title: Faker::Name.name,
			content_html: Faker::Lorem.paragraph,
			visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
			folder_id: client1_folder.id,
			workspace_id: client1.display_id,
			group_id: group.id
		  })
		  response.reload
		  response.association(:folder).load_target
		  response
		end

		let(:client3_folder) { create_folder_for_workspace(client3.display_id) }

		let(:inaccessible_response) do
		  response = create_response({
			title: Faker::Name.name,
			content_html: Faker::Lorem.paragraph,
			visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
			folder_id: client3_folder.id,
			workspace_id: client3.display_id
		  })
		  response.reload
		  response.association(:folder).load_target
		  response
		end

		let(:searchable_accessible_response) do
		  response = create_response({
			title: Faker::Name.name,
			content_html: Faker::Lorem.paragraph,
			visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
			folder_id: client1_folder.id,
			workspace_id: client1.display_id
		  })
		  response.reload
		  response.association(:folder).load_target
		  response
		end

		let(:searchable_inaccessible_response) do
		  response = create_response({
			title: Faker::Name.name,
			content_html: Faker::Lorem.paragraph,
			visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
			folder_id: client3_folder.id,
			workspace_id: client3.display_id
		  })
		  response.reload
		  response.association(:folder).load_target
		  response
		end

		let(:index_response_with_unloaded_folder) do
		  response = create_response({
			title: Faker::Name.name,
			content_html: Faker::Lorem.paragraph,
			visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
			folder_id: client1_folder.id,
			workspace_id: client1.display_id
		  })
		  response.reload
		  response
		end

		let(:search_response_with_unloaded_folder) do
		  response = create_response({
			title: Faker::Name.name,
			content_html: Faker::Lorem.paragraph,
			visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
			folder_id: client1_folder.id,
			workspace_id: client1.display_id
		  })
		  response.reload
		  response
		end

		context 'Positive Scenarios' do

		  before(:each) do
			log_in(agent_with_access)

			allow_any_instance_of(Helpdesk::CannedResponsesController).to receive(:accessible_from_es).and_return(nil)
			allow_any_instance_of(Helpdesk::CannedResponsesController).to receive(:current_user).and_return(agent_with_access)
			allow(agent_with_access).to receive(:user_workspaces).with(:manage_tickets).and_return([client1, client2].map { |c| double(display_id: c.display_id) })
		  end

		  it 'allows agent to see canned responses on ticket for accessible client' do
			allow_any_instance_of(Helpdesk::CannedResponsesController).to receive(:accessible_elements).and_return([accessible_response])
			get :index, params: { id: ticket.display_id }, format: 'json'
			expect(response).to have_http_status(:ok)
			response_ids = parsed_response['ca_responses'].values.flatten.map { |cr| cr['id'] }
			expect(response_ids).to include(accessible_response.id)
		  end

		  it 'correctly displays shared canned responses based on Available to settings' do
			allow_any_instance_of(Helpdesk::CannedResponsesController).to receive(:accessible_elements).and_return([shared_response])
			get :index, params: { id: ticket.display_id }, format: 'json'
			expect(response).to have_http_status(:ok)
			response_ids = parsed_response['ca_responses'].values.flatten.map { |cr| cr['id'] }
			expect(response_ids).to include(shared_response.id)
		  end
		end

		context 'Negative Scenarios' do
		  before(:each) do
			log_in(agent_with_access)
			User.current = agent_with_access
			# Stub ES to return nil so it falls back to database query
			allow_any_instance_of(Helpdesk::CannedResponsesController).to receive(:accessible_from_es).and_return(nil)
			# Stub accessible_ws to return accessible workspace IDs
			allow_any_instance_of(Helpdesk::CannedResponsesController).to receive(:accessible_ws).and_return([client1.display_id, client2.display_id])
		  end

		  it 'does not show canned responses from inaccessible workspaces in ticket side panel' do
			# Ensure responses exist in database
			accessible_response.reload
			inaccessible_response.reload
			get :index, params: { id: ticket.display_id }, format: 'json'
			expect(response).to have_http_status(:ok)
			response_ids = parsed_response['ca_responses'].values.flatten.map { |cr| cr['id'] }
			expect(response_ids).to include(accessible_response.id)
			expect(response_ids).not_to include(inaccessible_response.id)
		  end

		  it 'does not show canned responses from inaccessible workspaces when searching' do
			# Ensure responses exist in database
			searchable_accessible_response.reload
			searchable_inaccessible_response.reload
			get :search, params: { search_string: searchable_accessible_response.title, workspace_id: client1.display_id }, format: 'json'
			expect(response).to have_http_status(:ok)
			result_ids = parsed_response.map { |cr| cr['id'] }
			expect(result_ids).to include(searchable_accessible_response.id)
			expect(result_ids).not_to include(searchable_inaccessible_response.id)
		  end
		end
	  end
