require 'spec_helper'

RSpec.describe GroupsController do
	include TicketHelper
	include Redis::RedisKeys
	include Redis::OthersRedis
	include GroupHelper
	include Itil::ProblemHelper
	include RolesHelper
	include WorkspaceHelper
  include Itil::ItilModuleHelper
	setup :activate_authlogic

	before_all do
		User.reset_current
		@now = (Time.now.to_f*1000).to_i
		@user_1 = add_test_agent(@account)
		@test_group = create_group(@account, {:name => "Spec Testing Grp Helper"})
		@calendar = create_business_calendar('Grp business_calendar', @account)
		create_primary_email_config if @account.primary_email_config.blank?
		@primary_ws = Workspace.primary_workspace
	end

	before(:each) do
		@account.clear_account_features_cache
		allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
		@account.reload
		log_in(@agent)
	end

	it "should go to the Groups index page" do
		get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
		response.body.should =~ /Capacity Management Team/
		expect(response).to be_successful
	end

	it 'should redirect if non esm endpoint' do
		allow_any_instance_of(ActionDispatch::Request).to receive(:path).and_return('/groups')
		get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
		response.body.should =~ /redirected/
		response.body.should =~ %r{admin/agent_groups}
	end

	it "should create a new Group" do
		get :new, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, format: :html
		response.body.should =~ /Automatic Ticket Assignment/
		expect(response).to be_successful
		expect_any_instance_of(Group).to receive(:notify_admins).never
		get :create, params: { group: { name: "Spec Testing Grp #{@now}", business_function: 'it', description: Faker::Lorem.paragraph, business_calendar: @calendar.id,
																																														agent_list: "#{@agent.id}", ticket_assign_type: 1, assign_time: "1800", escalate_to: @user_1.id
		}, workspace_id: @primary_ws.display_id }, format: :html
		@account.groups.find_by(name: "Spec Testing Grp #{@now}").should_not be_nil
	end

	it "should create a new group with empty description" do
		group_name = Faker::Name.name
		post :create, params: { group: { name: group_name, business_function: 'it', description: ""}, workspace_id: @primary_ws.display_id }, format: :html
		created_group = @account.groups.find_by(name: group_name)
		expect(created_group.description).to be_nil
	end

	it "should update a new Group without business function field if redis key enabled" do
		begin
			@account.set_disable_esm_bf_mandate_key(true)
			test_group = create_group(@account)
			description = Faker::Lorem.paragraph
			put :update, params: { id: test_group.id, group: { description: description }, workspace_id: @primary_ws.display_id }, format: :html
			test_group.reload.description.should eql description
		ensure
			@account.remove_disable_esm_bf_mandate_key
		end
	end

	it "should not create a Group without the name" do
		post :create, params: { group: { name: "", business_function: 'it', description: Faker::Lorem.paragraph, business_calendar: @calendar.id,
									:agent_list => "#{@agent.id},#{@user_1.id}", :ticket_assign_type=> 1,
									:assign_time => "1800", :escalate_to => @agent.id
									}, workspace_id: @primary_ws.display_id
		}, format: :json
		expect(response.body).to include("Name can't be blank")
	end

  it "should send an approval for disable of add agent approval" do
    begin
			allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
			enable_resticted_groups_with_approvals
			agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
			test_group = create_group_with_agents(@account, {restricted: false, approval_required: true, agent_list: agents, leader_list: [agents[0]], observer_list: [agents[0]]})
      put :update, params: {
					id: test_group.id,
					group: {business_function: 'it', restricted: "1", approval_required: "0", agent_list: agents.join(','), leader_list: [agents[0]].join(','), observer_list: [agents[0]].join(',')
					}, workspace_id: @primary_ws.display_id }, format: :html
			test_group.reload
			approval_mapping = create_approval_mapping_with_approvals(test_group, {actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_TOKENS_BY_KEY[:disable_approval], approval_status: ApprovalModuleMapping::APPROVAL_TOKENS_BY_KEY[0]})
			expect(approval_mapping.approval_status).to eq(0)
    ensure
			remove_resticted_groups_with_approvals
    end
  end

	it "should not able to alter as true approval for disable of add agent approval when already a request is in pending" do
		begin
			allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
			allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
			enable_resticted_groups_with_approvals
			agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
			test_group = create_group_with_agents(@account, {restricted: false, approval_required: true, agent_list: agents, leader_list: [agents[0]], observer_list: [agents[0]]})
			put :update, params: {
					id: test_group.id,
					group: {business_function: 'it', restricted: "1", approval_required: "0", agent_list: agents.join(','), leader_list: [agents[0]].join(','), observer_list: [agents[0]].join(',')
					}, workspace_id: @primary_ws.display_id }, format: :html
			put :update, params: {
					id: test_group.id,
					group: {business_function: 'it', restricted: "1", approval_required: "1", agent_list: agents.join(','), leader_list: [agents[0]].join(','), observer_list: [agents[0]].join(',')
			}, workspace_id: @primary_ws.display_id }, format: :html
			test_group.reload
			approval_mapping = create_approval_mapping_with_approvals(test_group, {actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_TOKENS_BY_KEY[:disable_approval], approval_status: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:observer_leader_addition]})
			expect(test_group.approval_required).to eq(true)
			expect(approval_mapping.approval_status).to eq(0)
		ensure
			remove_resticted_groups_with_approvals
		end
	end

	it "should not able to alter as false approval for disable of add agent approval when already a request is in pending" do
		begin
			allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
			allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
			enable_resticted_groups_with_approvals
			agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
			test_group = create_group_with_agents(@account, {restricted: false, approval_required: true, agent_list: agents, leader_list: [agents[0]], observer_list: [agents[0]]})
			put :update, params: {
					id: test_group.id,
					group: {business_function: 'it', restricted: "1", approval_required: "0", agent_list: agents.join(','), leader_list: [agents[0]].join(','), observer_list: [agents[0]].join(',')
			}, workspace_id: @primary_ws.display_id }, format: :html
			put :update, params: {
					id: test_group.id,
					group: {business_function: 'it', restricted: "1", approval_required: "0", agent_list: agents.join(','), leader_list: [agents[0]].join(','), observer_list: [agents[0]].join(',')
			}, workspace_id: @primary_ws.display_id }, format: :html
			test_group.reload
			approval_mapping = create_approval_mapping_with_approvals(test_group, {actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_TOKENS_BY_KEY[:disable_approval], approval_status: ApprovalModuleMapping::ACTIONABLE_METHODS_TOKENS_BY_KEY[:requested]})
			expect(test_group.approval_required).to eq(false)
			expect(approval_mapping.approval_status).to eq(0)
		ensure
			remove_resticted_groups_with_approvals
		end
	end

	it "should create a new group as restricted and approval required and add leaders and raise member addition approvals" do
		allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
    @account.features.secret_groups.create
		group_name = Faker::Name.name
		member_agent = add_test_agent(@account)
		post :create, params: { group: { name: group_name, business_function: 'it', business_calendar: @calendar.id, agent_list: "#{@agent.id},#{member_agent.id}", leader_list: "#{@agent.id}", restricted: 1, approval_required: 1
		}, workspace_id: @primary_ws.display_id }, format: :html
		created_group = @account.groups.find_by(name: group_name)
		group_agents = created_group.agents.map(&:id)
		approval_mapping = create_approval_mapping_with_approvals(created_group, {actionable_data: member_agent.id})
		approval_entries = approval_mapping&.approvals
		expect(group_agents).to include(@agent.id)
		approval_entries.count.should eql created_group.leaders.count
		approval_mapping.should_not be_nil
		expect(created_group.approval_required).to be(false)
	end

	it "should edit the Group" do
	get :edit, params: { id: @test_group.id , workspace_id: @primary_ws.display_id }, format: :html
		response.body.should =~ /"#{@test_group.name}"/
	end

	it "should show the Group" do
		get :show, params: { id: @test_group.id , workspace_id: @primary_ws.display_id }, format: :html
		response.body.should =~ /redirected/
	end

	it "should update the Group" do
		expect_any_instance_of(Group).to receive(:notify_admins).never
		put :update, params: {
			:id => @test_group.id,
			group: {name: "Updated: Spec Testing Grp #{@now}", business_function: 'it',
				:description => Faker::Lorem.paragraph, :business_calendar => @calendar.id,
				:ticket_assign_type=> 0,
				:assign_time => "2500", :escalate_to => @agent.id
			}, workspace_id: @primary_ws.display_id }, format: :html
		@test_group.reload
		@test_group.name.should eql("Updated: Spec Testing Grp #{@now}")
		@test_group.escalate_to.should eql(@agent.id)
		@test_group.ticket_assign_type.should eql 0
	end

	it 'should update the group with invalid business calendar id' do
		put :update, params: {
			id: @test_group.id,
			group: {
				name: "Updated: Spec Testing Grp #{@now}", business_function: 'it',
				description: Faker::Lorem.paragraph,
				business_calendar: -9999,
				ticket_assign_type: 0,
				assign_time: '2500',
				escalate_to: @agent.id
			},
			workspace_id: @primary_ws.display_id
		}, format: :html
		response.body.should =~ /#{I18n.t('validation.invalid_value')}/
	end

	it "should add agents to the group" do
		expect_any_instance_of(Group).to receive(:notify_admins).never
		put :update, params: {
			:id => @test_group.id,
			group: {name: "Updated: Spec Testing Grp #{@now}", business_function: 'it',
				:description => Faker::Lorem.paragraph, :business_calendar => @calendar.id,
				:agent_list => "#{@agent.id}, #{@user_1.id}",
				:ticket_assign_type=> 1,
				:assign_time => "2500", :escalate_to => @agent.id
			}, workspace_id: @primary_ws.display_id }, format: :html
		@test_group.reload
		@test_group.name.should eql("Updated: Spec Testing Grp #{@now}")
		@test_group.escalate_to.should eql(@agent.id)
		@test_group.ticket_assign_type.should eql 1
		agent_list = [ @agent.id, @user_1.id ]
		agents_in_group = @test_group.agent_groups.map { |agent| agent.user_id }
		(agent_list.sort == agents_in_group.sort).should be true
	end

	it 'update should not add members who are not valid agents' do
		allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
		test_group = create_group(@account)
		requester, deactivated_agent = add_new_user(@account), add_test_agent(@account, {deleted: 1})
		put :update, params: { id: test_group.id, group: {business_function: 'it', agent_list: [requester.id, deactivated_agent.id].join(',')}, workspace_id: @primary_ws.display_id }, format: :html
		expect(test_group).not_to be_nil
		expect(test_group.agent_groups).to match_array([])
		expect(test_group.agents.count).to eq(0)
	end

	it "should add agents to the group with non-round robin but not create the list" do
		test_group = create_group(@account)
		Sidekiq::Testing.inline! do
		expect_any_instance_of(Group).to receive(:notify_admins).never
		put :update, params: {
			id: test_group.id,
			group: {name: "Updated: Spec Testing Grp #{@now}", business_function: 'it',
				:description => Faker::Lorem.paragraph, :business_calendar => @calendar.id,
				:ticket_assign_type=> 0,
				:assign_time => "2500", :escalate_to => @agent.id
			}, workspace_id: @primary_ws.display_id }, format: :html
    end
		test_group.reload
		test_group.name.should eql("Updated: Spec Testing Grp #{@now}")
		test_group.escalate_to.should eql(@agent.id)
		test_group.ticket_assign_type.should eql 0
		value = get_others_redis_list(test_group.round_robin_key)
		value.should be_empty
	end

	it "should add agents to the group with round robin and create the list" do
		expect_any_instance_of(Group).to receive(:notify_admins).never
		put :update, params: {
			:id => @test_group.id,
			group: {name: "Updated: Spec Testing Grp #{@now}", business_function: 'it',
				:description => Faker::Lorem.paragraph, :business_calendar => @calendar.id,
				:agent_list => "#{@agent.id},#{@user_1.id}",
				:ticket_assign_type=> 1,
				:assign_time => "2500", :escalate_to => @agent.id
			}, workspace_id: @primary_ws.display_id }, format: :html
		@test_group.reload
		@test_group.name.should eql("Updated: Spec Testing Grp #{@now}")
		@test_group.escalate_to.should eql(@agent.id)
		@test_group.ticket_assign_type.should eql 1
		user_ids = @test_group.agent_groups.available_agents.map(&:user_id).compact
		set_others_redis_lpush(@test_group.round_robin_key, user_ids) if user_ids.any?
		value = get_others_redis_rpoplpush(@test_group.round_robin_key, @test_group.round_robin_key)
		value.should_not be_nil
	end

	it "should remove agents from the group" do
		test_group = create_group(@account)
		Sidekiq::Testing.inline! do
		expect_any_instance_of(Group).to receive(:notify_admins).never
		put :update, params: {
			id: test_group.id,
			group: {name: "Updated: Spec Testing Grp #{@now}", business_function: 'it',
				:description => Faker::Lorem.paragraph, :business_calendar => @calendar.id,
				:agent_list => "",
				:ticket_assign_type=> 0,
				:assign_time => "2500", :escalate_to => @agent.id
			}, workspace_id: @primary_ws.display_id }, format: :html
    end
		test_group.reload
		test_group.name.should eql("Updated: Spec Testing Grp #{@now}")
		test_group.escalate_to.should eql(@agent.id)
		test_group.ticket_assign_type.should eql 0
		agents_in_group = test_group.agent_groups.map { |agent| agent.user_id }
		agents_in_group.include?(@agent.id).should be false
		value = get_others_redis_list(test_group.round_robin_key)
		value.should be_empty
	end

	it "should remove agents from the group and submit sidekiq job for TPCR assignee update" do
		Sidekiq::Worker.clear_all
		Sidekiq::Testing.fake! do
			expect_any_instance_of(Group).to receive(:notify_admins).never
			test_group = create_group(@account, {name: "Spec Testing Remove Agent from Grp for ticket update cases"})
			view_ticket_role = create_role({ name: "View_Tkt_role #{(Time.now.to_f * 1000).to_i}",
																			 privilege_list: ["manage_tickets"]})
			group_role_arr = [{ role_id: view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
			group_view_agent = add_agent(@account, {user_roles_attributes: group_role_arr, group_id: test_group.id })
			create_ticket({ status: 2 , responder_id: group_view_agent.id}, test_group)
			now = (Time.now.to_f * 1000).to_i
      put :update, params: {
					id: test_group.id,
					group: {name: "Updated: Spec Testing Grp #{now}", business_function: 'it',
										 description: Faker::Lorem.paragraph, business_calendar: @calendar.id,
										 agent_list: "",
										 ticket_assign_type: 0,
										 assign_time: "2500", escalate_to: @agent.id
					}, workspace_id: @primary_ws.display_id }, format: :html
      job = DetachGroupAndAgent.jobs
			expect( job.size == 1 )
			job.first['args'][0]['group_id'].should eql(test_group.id)
    end
	end

	it "should not update the Group without a name" do
		@test_group.reload
    initial_name = @test_group.name
		expect_any_instance_of(Group).to receive(:notify_admins).never
		put :update, params: {
			:id => @test_group.id,
			group: {name: "", business_function: 'it',
				:description => "Updated Description: Spec Testing Grp", :business_calendar => @calendar.id,
				:ticket_assign_type=> 0,
				:assign_time => "2500", :escalate_to => @agent.id
			}, workspace_id: @primary_ws.display_id }, format: :html
		@test_group.name.should eql(initial_name)
		@test_group.name.should_not eql ''
		@test_group.description.should_not eql 'Updated Description: Spec Testing Grp'
	end

	it 'should update group as restricted group if secret groups is enabled' do
		@account.enable_restricted_groups_in_secondary_workspaces!
		@account.features.secret_groups.create
		@primary_ws.make_current
		test_group = create_group(@account)
		subject = "mailer_notifier.security_notification.group_marked_restricted_subject"
		expect_any_instance_of(Group).to receive(:notify_admins).with(instance_of(Group), subject, 'agent_group_restricted_changed', instance_of(Hash), instance_of(Hash)).once
		put :update, params: {id: test_group.id, group: {business_function: 'it', restricted: 1, agent_list: "#{@agent.id}", leader_list: "#{@agent.id}", ticket_assign_type: 0, assign_time: 2500, escalate_to: @agent.id
		    }, workspace_id: @primary_ws.display_id }, format: :html
		test_group.reload
		expect(test_group.restricted).to be(true)
	end

	it 'should update group as unrestricted group if secret groups is enabled' do
		@account.enable_restricted_groups_in_secondary_workspaces!
		@account.features.secret_groups.create
		test_group = create_group(@account, restricted: true, agent_list: [@agent.id], leader_list: [@agent.id])
		subject = "mailer_notifier.security_notification.group_marked_unrestricted_subject"
		expect_any_instance_of(Group).to receive(:notify_admins).with(instance_of(Group), subject, 'agent_group_restricted_changed', instance_of(Hash), instance_of(Hash)).once
		put :update, params: {id: test_group.id, group: { business_function: 'it', restricted: 0, ticket_assign_type: 0, assign_time: 2500, escalate_to: @agent.id
		}, workspace_id: @primary_ws.display_id }, format: :html
		test_group.reload
		expect(test_group.restricted).to be(false)
	end

	it 'should not update group as restricted group if restricted groups is not enabled' do
		@account.features.secret_groups.destroy
		test_group = create_group(@account)
		expect_any_instance_of(Group).to receive(:notify_admins).never
		put :update, params: {id: test_group.id, group: { business_function: 'it', restricted: 1, ticket_assign_type: 0, assign_time: 2500, escalate_to: @agent.id
		}, workspace_id: @primary_ws.display_id }, format: :html
		test_group.reload
		expect(test_group.restricted).to be(false)
		@account.features.secret_groups.create
	end

	it 'should update group as approval required if secret groups is enabled' do
		@account.enable_restricted_groups_in_secondary_workspaces!
		@account.features.secret_groups.create
		test_group = create_group(@account)
		put :update, params: {id: test_group.id, group: { business_function: 'it', restricted: 1, approval_required: "true",  agent_list: "#{@agent.id}", leader_list: "#{@agent.id}", ticket_assign_type: 0, assign_time: 2500, escalate_to: @agent.id
		}, workspace_id: @primary_ws.display_id }, format: :html
		test_group.reload
		expect(test_group.approval_required).to be(true)
	end

	it "should raise member addition approvals for approval_required groups" do
		allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
		allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
		@account.features.secret_groups.create
		member_agent = add_test_agent(@account)
		test_group = create_group_with_agents(@account, restricted: false, approval_required: true, agent_list: [@agent.id], leader_list: [@agent.id])
		put :update, params: {id: test_group.id, group: { business_function: 'it', agent_list: "#{@agent.id},#{member_agent.id}", leader_list: "#{@agent.id}"
		}, workspace_id: @primary_ws.display_id }, format: :html
		test_group.reload
		group_agents = test_group.agents.map(&:id)
		approval_mapping = create_approval_mapping_with_approvals(test_group, {actionable_data: member_agent.id})
		approval_entries = approval_mapping.approvals
		expect(group_agents).to include(@agent.id)
		approval_entries.count.should eql test_group.leaders.count
		approval_mapping.should_not be_nil
	end

	it "should cancel member addition approvals for approval_required groups" do
		allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
		allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
		@account.features.secret_groups.create
		member_agent = add_test_agent(@account)
		test_group = create_group_with_agents(@account, restricted: false, approval_required: true, agent_list: [@agent.id], leader_list: [@agent.id])
		put :update, params: {id: test_group.id, group: { business_function: 'it', agent_list: "#{@agent.id},#{member_agent.id}", leader_list: "#{@agent.id}"
		}, workspace_id: @primary_ws.display_id }, format: :html
		test_group.reload
		put :update, params: {id: test_group.id, group: { business_function: 'it', agent_list: "#{@agent.id}", leader_list: "#{@agent.id}"
		}, workspace_id: @primary_ws.display_id }, format: :html
		group_agents = test_group.agents.map(&:id)
		approval_mapping = create_approval_mapping_with_approvals(test_group, {actionable_data: member_agent.id, approval_status: ApprovalModuleMapping::APPROVAL_TOKENS_BY_KEY[3]})
		approval_entries = approval_mapping.approvals
		expect(group_agents).not_to include(member_agent.id)
		approval_mapping.approval_status.should eql(3)
	end

	it "should update leader without approval when approval required is set in same transaction" do
		@account.enable_restricted_groups_in_secondary_workspaces!
		@account.features.secret_groups.create
		allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
		member_agent = add_test_agent(@account)
		test_group = create_group(@account)
		put :update, params: {id: test_group.id, group: { business_function: 'it', restricted: 1, approval_required: "true", agent_list: "#{@agent.id},#{member_agent.id}", leader_list: "#{@agent.id}"
			}, workspace_id: @primary_ws.display_id }, format: :html
		test_group.reload
		group_agents = test_group.agents.map(&:id)
		approval_mapping = test_group.approval_module_mappings
		approval_entries = approval_mapping.map(&:approvals)
		expect(group_agents).to include(@agent.id)
		expect(test_group.leaders.map(&:id)).to include(@agent.id)
		approval_entries.count.should eql test_group.leaders.count
		approval_mapping.count.should eql 1
  	end

	it "should delete a Group" do
		group = create_group(@account, { name: "Test Group #{Time.zone.now}" } )
		delete :destroy, params: { id: group.id , workspace_id: @primary_ws.display_id }, format: :html
		@account.groups.find_by(id: group.id).should be_nil
  end

	it "should send approvals for approval_required group deletion" do
		allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
		@account.features.secret_groups.create
		test_group = create_group_with_agents(@account, restricted: true, approval_required: true, agent_list: [@agent.id], leader_list: [@agent.id])
		delete :destroy,  params: { id: test_group.id , workspace_id: @primary_ws.display_id, group: { approval_module_mappings_attributes: [{ actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_group], approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested]}] } }, format: :html
		approval_mapping = test_group.approval_module_mappings.find_by(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_group])
		approval_mapping.approval_status.should eql(0)
	end

	it "should nullify email_configs while deleting a Group" do
		Sidekiq::Testing.fake! do
			group = create_group(@account, { name: Faker::Name.name })
			email_config = @account.email_configs.build({name: 'Test Account', to_email: Faker::Internet.email, reply_email: Faker::Internet.email, active: false, group_id: group.id})
			email_config.save!
			Sidekiq::Worker.clear_all
			expected_exec_methods = { exec_method_name: { send_to_esv2_and_central: [true] }}
			expect { group.destroy }.to change( NullifyGroupDependents.jobs, :size).by(1)
			esv2_job = NullifyGroupDependents.jobs[0]['args'][0]
			expect(esv2_job['ticket_nullify_params'].deep_symbolize_keys).to eq(expected_exec_methods)
		end
	end

	context "Cases for observer mode", :sidekiq_testing_inline do
		before_all do
			@test_group1 = create_group(@account, {:name => "Spec Testing Grp Helper"})
			@account.add_feature(:agent_assignability)
			@account.reset_feature_from_cache_variable
		end

		after(:all) do
			@account.remove_feature(:agent_assignability)
			@account.reset_feature_from_cache_variable
		end

		it "should create a new Group with observers" do
			allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
			post :create, params: {
				group: {
					name: "Spec Testing Grp with Observer #{@now}",
					business_function: 'it',
					description: Faker::Lorem.paragraph,
					business_calendar: @calendar.id,
					agent_list: "#{@agent.id}, #{@user_1.id}",
					observer_list: "#{@user_1.id}"
				}, workspace_id: @primary_ws.display_id }, format: :html
			group1 = @account.groups.find_by(name: "Spec Testing Grp with Observer #{@now}")
			group1.should_not be_nil
			agent_list = [ @agent.id, @user_1.id ]
			agents_in_group = group1.agent_groups.map { |agent| agent.user_id }
			(agent_list.sort == agents_in_group.sort).should be true
			group1.agent_groups.find_by(user_id: @user_1.id).observer.should be true
		end

		it "should add agents to the group with observer" do
			allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
			@account.reload
			put :update, params: {
				id: @test_group.id,
				group: {
					name: "Updated: Spec Testing Grp Observer #{@now}",
					business_function: 'it',
					description: Faker::Lorem.paragraph,
					business_calendar: @calendar.id,
					agent_list: "#{@agent.id}, #{@user_1.id}",
					observer_list: "#{@user_1.id}"
				}, workspace_id: @primary_ws.display_id }, format: :html
			@test_group.reload
			@test_group.name.should eql("Updated: Spec Testing Grp Observer #{@now}")
			agent_list = [ @agent.id, @user_1.id ]
			agents_in_group = @test_group.agent_groups.map { |agent| agent.user_id }
			(agent_list.sort == agents_in_group.sort).should be true
			@test_group.agent_groups.find_by(user_id: @user_1.id).observer.should be true
	end

		it "should not add an observer to round robin list" do
			allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
			put :update, params: {
				:id => @test_group1.id,
				:group => {
					:agent_list => "#{@agent.id},#{@user_1.id}",
					business_function: 'it',
					:observer_list => "#{@user_1.id}",
					:ticket_assign_type=> 1,
					:assign_time => "2500"
				}, workspace_id: @primary_ws.display_id }, format: :html
			@test_group1.reload
			@test_group1.ticket_assign_type.should eql 1
			user_ids = @test_group1.agent_groups.available_agents.map(&:user_id).compact
			value = get_others_redis_list(@test_group1.round_robin_key)
			expect(user_ids).not_to include(@user_1.id)
			expect(value).not_to include(@user_1.id.to_s)
		end

		it "should remove an observer from the round robin list" do
			allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
			test_group = create_group(@account)
			Sidekiq::Testing.inline! do
			put :update, params: {
				id: test_group.id,
				group: {
					business_function: 'it',
					agent_list: "#{@agent.id},#{@user_1.id}",
					observer_list: "#{@agent.id}",
				}}
      end
			test_group.reload
			user_ids = test_group.agent_groups.available_agents.map(&:user_id).compact
			value = get_others_redis_list(test_group.round_robin_key)
			expect(user_ids).not_to include(@agent.id)
			expect(value).not_to include(@agent.id.to_s)
		end
	end

	context 'Restricted Groups', :sidekiq_testing_inline do
		before(:each) do
			allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      @account.features.secret_groups.create
      @agents = [add_test_agent(@account).id, add_test_agent(@account).id, add_test_agent(@account).id]
			allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
			@primary_ws = Workspace.primary_workspace
		end

    it "should create a new group as restricted without leader for restricted_groups enabled" do
	  @account.enable_restricted_groups_in_secondary_workspaces!
      group_name = Faker::Name.name
      expect_any_instance_of(Group).to receive(:notify_admins).never
      expect(UserNotifier).to receive(:send_with_sidekiq).with(:notify_group_membership_changes, instance_of(Hash)).never
      post :create, params: { group: { name: group_name, business_function: 'it', business_calendar: @calendar.id, agent_list: "#{@agent.id}", restricted: true }, workspace_id: @primary_ws.display_id }, format: :html
      @account.groups.find_by(name: group_name).should_not be_nil
    end

    it 'should not update as restricted without leader if restricted groups is enabled' do
      test_group = create_group(@account)
      expect_any_instance_of(Group).to receive(:notify_admins).never
			expect(UserNotifier).to receive(:send_with_sidekiq).with(:notify_group_membership_changes, instance_of(Hash)).never
      put :update, params: {id: test_group.id, group: { business_function: 'it', restricted: 1, ticket_assign_type: 0, assign_time: 2500, escalate_to: @agent.id }, workspace_id: @primary_ws.display_id }, format: :html
      test_group.reload
      expect(test_group.restricted).to be(false)
    end

    it 'should update group even without leader if restricted groups is not enabled' do
      @account.features.secret_groups.destroy
      test_group = create_group(@account)
      expect_any_instance_of(Group).to receive(:notify_admins).never
			expect(UserNotifier).to receive(:send_with_sidekiq).with(:notify_group_membership_changes, instance_of(Hash)).never
      put :update, params: {id: test_group.id, group: { business_function: 'it', ticket_assign_type: 0, assign_time: 2500, escalate_to: @agent.id }, workspace_id: @primary_ws.display_id }, format: :html
      test_group.reload
      expect(test_group.assign_time).to be(2500)
      @account.features.secret_groups.create
    end

    it 'should update group as unrestricted group if restricted groups is enabled' do
	  allow_any_instance_of(Account).to receive(:restricted_groups_enabled_esm_or_non_esm_account?).and_return(true)
      test_group = create_group_with_agents(@account, {restricted: true, agent_list: @agents, leader_list: @agents[0..1]})
      put :update, params: {id: test_group.id, workspace_id: @primary_ws.display_id, group: { business_function: 'it', restricted: 0, agent_list: @agents.join(','), assign_time: 2500, escalate_to: @agent.id } }, format: :html
      test_group.reload
      expect(test_group.restricted).to be(false)
      expect(test_group.agent_groups.map(&:leader).uniq).to match_array([false])
    end
	end

  context 'For MSP Account', account_mode: :msp do
    let(:calendar) { create_ws_business_calendar("#{Faker::Name.name} test calendar", Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, @account) }
    let(:global_ws) { @account.global_workspace_from_cache }
    let(:group_name) { Faker::Name.name }
    let(:group) { create_group(@account, { workspace_id: global_ws.display_id, business_calendar: calendar.id, business_function: 'it', agent_list: @agent.id, ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin], assign_time: Group::ASSIGNTIME.to_h[:half], escalate_to: @user_1.id }) }

    context '#create' do
      it 'should create a new group' do
        post :create, params: { group: { name: group_name, description: Faker::Lorem.paragraph, business_calendar: calendar.id,
																				agent_list: "#{@agent.id}", ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin], assign_time: Group::ASSIGNTIME.to_h[:half], escalate_to: @user_1.id
				}, workspace_id: global_ws.display_id }, format: :html
        expect(@account.groups.find_by(name: group_name)).to_not be_nil
				expect(response).to have_http_status(:found)
				expect(response.body).to match('redirected')
      end

      it 'should not create group when workspace id is not global' do
        post :create, params: { group: { name: group_name, description: Faker::Lorem.paragraph, business_calendar: calendar.id,
																				agent_list: "#{@agent.id}", ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin], assign_time: Group::ASSIGNTIME.to_h[:half], escalate_to: @user_1.id
				}, workspace_id: @primary_ws.display_id }, format: :html
				expect(@account.groups.find_by(name: group_name)).to be_nil
				expect(response).to have_http_status(:not_found)
      end

      it 'should set business function when creating a group' do
        post :create, params: { group: { name: group_name, description: Faker::Lorem.paragraph, business_calendar: calendar.id,
                               agent_list: @agent.id, ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin], assign_time: Group::ASSIGNTIME.to_h[:half], escalate_to: @user_1.id },
                               workspace_id: global_ws.display_id }
				expect(@account.groups.find_by(name: group_name).business_function).to eq('it')
				expect(response).to have_http_status(:found)
				expect(response.body).to match('redirected')
      end

			it 'should not create group when business calendar does not belong to the same workspace' do
        ws_calendar = create_ws_business_calendar("#{Faker::Name.name} test calendar", Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, @account)
        post :create, params: { group: { name: group_name, description: Faker::Lorem.paragraph, business_calendar: ws_calendar.id,
																				agent_list: @agent.id, ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin], assign_time: Group::ASSIGNTIME.to_h[:half], escalate_to: @user_1.id },
															 workspace_id: global_ws.display_id }
				expect(@account.groups.find_by(name: group_name)).to be_nil
				expect(response).to have_http_status(:ok)
        expect(response).to render_template('groups/new')
			end
    end

    context '#update' do
      let(:updated_group_name) { "#{Faker::Name.name} - updated" }

			it 'should update group' do
				put :update, params: {id: group.id, group: { name: updated_group_name }, workspace_id: global_ws.display_id }, format: :html
				group.reload
				expect(group.name).to eq(updated_group_name)
				expect(response).to have_http_status(:found)
				expect(response.body).to match('redirected')
			end

			it 'should not update group when workspace id is not global' do
				put :update, params: {id: group.id, group: { name: updated_group_name }, workspace_id: @primary_ws.display_id }, format: :html
				group.reload
				expect(group.name).to_not eq(updated_group_name)
				expect(response).to have_http_status(:not_found)
			end

			it 'should not set business function when updating a group' do
				put :update, params: {id: group.id, group: { name: updated_group_name, business_function: 'hr' }, workspace_id: global_ws.display_id }, format: :html
				group.reload
				expect(group.business_function).to_not eq('hr')
				expect(response).to have_http_status(:found)
				expect(response.body).to match('redirected')
			end

			it 'should not update group when business calendar does not belong to the same workspace' do
				ws_calendar = create_ws_business_calendar("#{Faker::Name.name} test calendar", Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, @account)
				put :update, params: {id: group.id, group: { name: updated_group_name, business_calendar: ws_calendar.id }, workspace_id: global_ws.display_id }, format: :html
        group.reload
				expect(group.name).to_not eq(updated_group_name)
        expect(group.business_calendar).to_not eq(ws_calendar.id)
				expect(response).to have_http_status(:ok)
				expect(response).to render_template('groups/edit')
      end
    end

    context '#destroy' do
			it 'should destroy group' do
				delete :destroy, params: {id: group.id, workspace_id: global_ws.display_id }, format: :html
				expect(@account.groups.find_by(id: group.id)).to be_nil
				expect(response).to have_http_status(:ok)
      end

      it 'should throw not found when group id is invalid' do
				delete :destroy, params: {id: Faker::Number.number.to_i, workspace_id: global_ws.display_id }, format: :html
				expect(@account.groups.find_by(id: group.id)).to_not be_nil
				expect(response).to have_http_status(:not_found)
			end

			it 'should not destroy group when workspace id is not global' do
				delete :destroy, params: {id: group.id, workspace_id: @primary_ws.display_id }, format: :html
				expect(@account.groups.find_by(id: group.id)).to_not be_nil
				expect(response).to have_http_status(:not_found)
			end
    end
  end
end
