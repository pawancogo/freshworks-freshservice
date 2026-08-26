# frozen_string_literal: true

require 'spec_helper'
require 'sidekiq/testing'
require Rails.root.join('spec/lib/data_version/model_spec.rb')
require Rails.root.join('spec/vendor/gems/xss/lib/html_sanitizer/constants.rb')

describe Group do
  include TicketHelper
  include SolutionsHelper
  include Itil::ItilModuleHelper
  include GroupHelper
  include Redis::RedisKeys
  include Redis::OthersRedis
  include WorkspaceHelper

  before(:each) do
    @agent.make_current
    @group = create_group(@account, {ticket_assign_type: 1, name: Faker::Name.name})
    @account.features.round_robin.create
  end

  context '#account-data-version' do
    it_should_behave_like :AccountDataVersion, :groups

    it 'Only Group instance should update update_version_timestamp' do
       before_val = DataVersion::Account.get(@account.id)
       @group.send(:validate_timestamp_update)
       expect(DataVersion::Account.get(@account.id)).not_to eq(before_val)
     end

    it 'Cab Instance should not update update_version_timestamp' do
       before_val = DataVersion::Account.get(@account.id)
       @cab_group = create_itil_cab
       @cab_group.send(:validate_timestamp_update)
       expect(DataVersion::Account.get(@account.id)).to eq(before_val)
     end
  end

  context 'Update association ES' do
    it 'should enqueue bulk search reindex job for ticket/change/release association when there is update in name' do
      new_group = create_group(@account, {ticket_assign_type: 1, name: Faker::Name.name})
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        new_group.update(name: Faker::Lorem.words(number: 2).join(' '))
        es_bulk_jobs = Sidekiq::Worker.jobs.select { |job| job['queue'] == 'es_bulk_index' }
        expect(es_bulk_jobs.size).to be_eql(3) # one each for ticket, change and release
      end
    end
  end

  context 'xss sanitization' do
    it 'should not allow saving of group name which may lead to xss injection' do
      HtmlSanitizer::HTML_AMP_INPUT_OUTPUT.each do |input, expected_output|
        new_group = create_group(@account, {name: input})
        expect(CGI.unescapeHTML(new_group.name)).to(eq(expected_output))
        new_group.delete
      end
    end
  end

  it 'should belong to an account' do
    @group.account_id.should_not be_nil
  end

  it 'should have default as ticket assign type for groups unless specified' do
    @group1 = create_group(@account, {name: Faker::Name.name})
    @group1.ticket_assign_type.should == Group::TICKET_ASSIGN_TYPE[:default]

  end

  it 'should not return next available agent for non-round robin groups' do
    @group4 = create_group(@account, {ticket_assign_type: 0, name: Faker::Name.name})
    @group4.next_available_agent.should be_nil
  end

  it 'should return next available agent for round robin groups if available' do

    @group_six = create_group(@account, {ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin],
                     name: Faker::Name.name})
    @ag1 = add_agent_to_account(@account, { first_name: 'testing', last_name: 'lname', email: Faker::Internet.email,
                                          active: 1, available: true})
    # creating an unavailable agent
    @ag2 = add_agent_to_account(@account, { first_name: 'testing', last_name: 'lname', email: Faker::Internet.email,
                                          active: 1, available: false})

    Resque.inline = true
    @group_six.agents << @ag1.user
    @group_six.agents << @ag2.user
    user_ids = @group_six.agent_groups.available_agents.map(&:user_id)
    set_others_redis_lpush(@group_six.round_robin_key, user_ids) if user_ids.any?
    @group_six.next_available_agent.should_not be_nil
    Resque.inline = false

  end

  it 'should say whether its eligible for round robin or not'  do
   @group5 = create_group(@account, {ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:default],
                     name: Faker::Name.name})
   @group5.round_robin_enabled?.should == false

   @group6 = create_group(@account, {ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin],
                   name: Faker::Name.name})
   @group6.round_robin_enabled?.should be true

 end

  it 'should create a list if group is created with round robon' do
    @group6 = create_group(@account, {ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin],
                      name: Faker::Name.name})

    @ag3 = add_agent_to_account(@account, { first_name: 'testing', last_name: 'lname', email: Faker::Internet.email,
                                            active: 1,
                                            group_id: @group.id})
    # creating an unavailable agent
    @ag4 = add_agent_to_account(@account, { first_name: 'testing', last_name: 'lname', email: Faker::Internet.email,
                                          active: 1,
                                          group_id: @group.id, available: 0})
    value = get_others_redis_list(@group6.round_robin_key)
    value.should_not be_nil
  end

  it 'should not create a list if group is created without round robin' do
    @group7 = create_group(@account, {ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:default],
                      name: Faker::Name.name})
    value = get_others_redis_list(@group7.round_robin_key)
    value.should be_empty
  end

  it 'should create a list if group is updated with round_robin' do
    @group8 = create_group(@account, {name: Faker::Name.name})
    @group8.ticket_assign_type = Group::TICKET_ASSIGN_TYPE[:round_robin]
    @group8.save
    @ag1 = add_agent_to_account(@account, { first_name: 'testing', last_name: 'lname', email: Faker::Internet.email,
                                            active: 1, group_id: @group8.id})

    value = get_others_redis_list(@group8.round_robin_key)
    value.should_not be_nil
  end

  it 'should not have a list if group is updated without round_robin' do
    @group9 = create_group(@account, {ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin],
                      name: Faker::Name.name})
    @group9.ticket_assign_type = Group::TICKET_ASSIGN_TYPE[:default]
    @group.save
    value = get_others_redis_list(@group9.round_robin_key)
    value.should be_empty
  end

  it 'should delete the round robin list after group deletion' do
    @group9 = create_group(@account, {ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin],
                      name: Faker::Name.name})

    key = @group9.round_robin_key
    value = get_others_redis_list(key)
    value.should_not be_nil

    @group.delete
    value = get_others_redis_list(key)
    value.should be_empty
  end

  it 'should delete the round robin list after group is updated with round_robin turned off' do
    @group9 = create_group(@account, {ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin],
                      name: Faker::Name.name})

    key = @group9.round_robin_key
    value = get_others_redis_list(key)
    value.should_not be_nil

    @group9.ticket_assign_type = Group::TICKET_ASSIGN_TYPE[:default]
    @group9.save

    value = get_others_redis_list(key)
    value.should be_empty
  end

  context 'AuditLog' do
    context 'should enqueue a sidekiq job' do
      before(:each) do
         @audit_group = create_group(@account, {ticket_assign_type: 1, name: Faker::Name.name})
        @audit_group.instance_variable_set(:@central_changes, nil)
        Sidekiq::Worker.clear_all
        @audit_ip = IPAddr.new(rand(2**32), Socket::AF_INET).to_s
        Thread.current[:client_ip] = @audit_ip
      end

      it 'when a group is created' do
        Sidekiq::Testing.fake! do
          new_group = create_group(@account, { ticket_assign_type: 1, name: Faker::Name.name })
          job = Sidekiq::Worker.jobs.select { |job| job['args'][0].dig('params', 'payload_type') == 'group_create' }.first
          params = job['args'][0]['params']
          properties = params['central_properties']
          expect(properties['id']).to eq(new_group.id)
          expect(properties['name']).to eq(new_group.name)
          expect(params['event_info']['ip_address']).to eq(@audit_ip)
        end
      end

      it 'when a group is deleted' do
        Sidekiq::Testing.fake! do
          new_group = create_group(@account, { ticket_assign_type: 1, name: Faker::Name.name })
          Sidekiq::Worker.clear_all
          @agent.make_current
          new_group.destroy
          job = Sidekiq::Worker.jobs.select { |job| job['args'][0].dig('params', 'payload_type') == 'group_destroy' }.first
          params = job['args'][0]['params']
          properties = params['central_properties']
          expect(properties['id']).to eq(new_group.id)
          expect(properties['name']).to eq(new_group.name)
          expect(params['event_info']['ip_address']).to eq(@audit_ip)
        end
      end

      it 'when a group name changes' do
        Sidekiq::Testing.fake! do
          new_name = Faker::Name.name
          @audit_group.update(name: new_name)
          job = Sidekiq::Worker.jobs.select { |job| job['args'][0].dig('params', 'payload_type') == 'group_update' }.first
          params = job['args'][0]['params']
          properties = params['central_properties']
          changes = params['central_changes']
          expect(changes['model_changes']['name'][1]).to eq(new_name)
          expect(properties['id']).to eq(@audit_group.id)
          expect(properties['name']).to eq(@audit_group.name)
          expect(params['event_info']['ip_address']).to eq(@audit_ip)
        end
      end

      it 'when an agent is added to a group' do
        @audit_group.reload
        Sidekiq::Testing.fake! do
          agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
                                                   active: 1, role: 1, group_id: @audit_group.id })
          job = Sidekiq::Worker.jobs.select { |job| job['args'][0].dig('params', 'payload_type') == 'group_update' }.first
          params = job['args'][0]['params']
          properties = params['central_properties']
          changes = params['central_changes']
          expect(changes['model_changes']['agents']['add']).to be_an_instance_of(Array)
          agent_hash = changes['model_changes']['agents']['add'].first
          expect(agent_hash['id']).to eq(agent.id)
          expect(agent_hash['name']).to eq(agent.user.name)
          expect(agent_hash['email']).to eq(agent.user.email)
          expect(properties['id']).to eq(@audit_group.id)
          expect(properties['name']).to eq(@audit_group.name)
          expect(params['event_info']['ip_address']).to eq(@audit_ip)
        end
      end

      it 'when an agent is deleted from a group' do
        @audit_group.reload
        Sidekiq::Testing.fake! do
          agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
                                                   active: 1, role: 1, group_id: @audit_group.id })
          Sidekiq::Worker.clear_all
          agent.reload.agent_groups.first.destroy
          job = Sidekiq::Worker.jobs.select { |job| job['args'][0].dig('params', 'payload_type') == 'group_update' }.first
          params = job['args'][0]['params']
          properties = params['central_properties']
          changes = params['central_changes']
          expect(changes['model_changes']['agents']['remove']).to be_an_instance_of(Array)
          agent_hash = changes['model_changes']['agents']['remove'].first
          expect(agent_hash['id']).to eq(agent.id)
          expect(agent_hash['name']).to eq(agent.user.name)
          expect(agent_hash['email']).to eq(agent.user.email)
          expect(properties['id']).to eq(@audit_group.id)
          expect(properties['name']).to eq(@audit_group.name)
          expect(params['event_info']['ip_address']).to eq(@audit_ip)
        end
      end
    end

    context 'should not enqueue a sidekiq job' do
      before(:each) do
        @audit_group = create_group(@account, {ticket_assign_type: 1, name: Faker::Name.name})
        @audit_group.instance_variable_set(:@central_changes, nil)
        Sidekiq::Worker.clear_all
      end

      it "when anything other than group's name changes" do
        Sidekiq::Testing.fake! do
          @audit_group.update(description: Faker::Name.name)
          job = FreshPipe.jobs.select { |job| job['args'][0]['target'] == 'group' }.first
          expect(job).to eq(nil)
        end
      end
    end
  end

  context 'restricted group' do
    before(:each) do
      @account.features.secret_groups.create
      role_id = @account.roles.find_by(name: 'Admin')&.id
      @agents = [add_test_agent(@account, {role: role_id}).id, add_test_agent(@account, {role: role_id}).id, add_test_agent(@account, {role: role_id}).id]
    end

    it 'should create a group with a group leader for restricted group' do
      group_name = Faker::Name.name
      Group.new({name: group_name, restricted: true, agent_groups_attributes: [{user_id: @agents[0]}, {user_id: @agents[1], leader: false}, {user_id: @agents[2], leader: true}]}).save
      created_group = @account.groups.find_by(name: group_name)
      expect(created_group).to_not be_nil
      expect(created_group.restricted).to be(true)
      expect(created_group.agent_groups.count).to eq(@agents.count)
      expect(created_group.agent_groups.find_by(user_id: @agents[2]).leader).to be(true)
    end

    it 'should not create a group without a group leader for restricted group' do
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
      group = Group.create({name: Faker::Name.name, restricted: true, agent_groups_attributes: [{user_id: @agents[0]}, {user_id: @agents[1]}, {user_id: @agents[2]}]})
      expect(group.errors.messages[:base]). to match_array([I18n.t('group.invalid_group_leader')])
    end

    it 'should not allow the only group leader to be removed from the group' do
      group = create_group_with_agents(@account, {restricted: true, agent_list: @agents, leader_list: [@agents[0]], observer_list: [@agents[0]]})
      group.reload
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
      ag = group.agent_groups.find_by(user_id: @agents[0])
      update_result = group.update({agent_groups_attributes: [{id: ag.id, _destroy: 1}]})
      expect(update_result).to be(false)
      expect(group.errors.messages[:base]). to match_array([I18n.t('group.invalid_group_leader')])
    end

    it 'should create a group without a group leader for non restricted group' do
      group_name = Faker::Name.name
      create_group_with_agents(@account, {name: group_name, restricted: false, agent_list: @agents, leaders: [], observer_list: []})
      created_group = @account.groups.find_by(name: group_name)
      expect(created_group).to_not be_nil
      expect(created_group.restricted).to be(false)
      expect(created_group.agent_groups.count).to eq(@agents.count)
      expect(created_group.agent_groups.map(&:leader).uniq).to match_array([false])
    end
  end

  context 'OCS - EP.' do

    before(:each) do
      @account.features.oncall_scheduling.create
    end

    context 'When non-ocs group is deleted' do
      it 'should not trigger ocs ep' do
        @user = create_dummy_customer
        @user.make_current
        Sidekiq::Testing.fake! do
         sample_group = create_group(@account, { name: Faker::Name.name })
         5.times { create_ticket({status: 2}, sample_group) }
         expected_exec_methods = { exec_method_name: { send_to_esv2_and_central: [true] }}
         Sidekiq::Worker.clear_all
         expect { sample_group.destroy }.to change( NullifyGroupDependents.jobs, :size).by(1)
         esv2_job = NullifyGroupDependents.jobs[0]['args'][0]
         expect(esv2_job['ticket_nullify_params'].deep_symbolize_keys).to eq(expected_exec_methods)
       end
      end
    end

    context 'when ocs group is deleted' do
      it 'should not trigger ocs ep if the ticket count is 0' do
        @user = create_dummy_customer
        @user.make_current
        ocs_group = create_group(@account, { name: Faker::Name.name, ocs_schedule_id: 5 })
        Sidekiq::Worker.clear_all
        expect { ocs_group.destroy }.to change(UpdateAllBatchPerform.jobs, :size).by(0)
      end

      it 'should trigger ocs ep' do
        @user = create_dummy_customer
        @user.make_current
        Sidekiq::Testing.fake! do
         ocs_group = create_group(@account, { name: Faker::Name.name, ocs_schedule_id: 5 })
         5.times { create_ticket({status: 2}, ocs_group) }
         grp_tkt_ids = ocs_group.tickets.map(&:id)
         Sidekiq::Worker.clear_all
         expected_exec_methods = { exec_method_name: { send_to_esv2_and_central: [true] , trigger_ep_on_responder_delete: [{ deleted_group_id: ocs_group.id, del_gp_sch_id: 5 }] } }
         expect(Ocs::Worker::DeleteSchedule).to receive(:enqueue).with({schedule_id: ocs_group.ocs_schedule_id})

         expect { ocs_group.destroy }.to change(NullifyGroupDependents.jobs, :size).by(1)
         esv2_job = NullifyGroupDependents.jobs[0]['args'][0]

         expect(esv2_job['ticket_nullify_params'].deep_symbolize_keys).to eq(expected_exec_methods)
       end
      end
    end
  end

  context 'OCS - ResponderGroups' do
    it 'when ocs group deleted, trigger background job to destroy ticket_responders' do
      @user = create_dummy_customer
      @user.make_current
      Sidekiq::Testing.fake! do
        ocs_group = create_group(@account, { name: Faker::Name.name, ocs_schedule_id: 5 })
        create_ticket({status: 2}, ocs_group)
        Sidekiq::Worker.clear_all
        expect { ocs_group.destroy! }.to change(Ticket::TicketRespondersDestroyWorker.jobs, :size).by(1)
        destroy_job = Ticket::TicketRespondersDestroyWorker.jobs[0]['args'][0]
        expect(destroy_job['object_id']).to eq(ocs_group.id)
        expect(destroy_job['object_name']).to eq(ocs_group.name)
      end
    end

    it 'when group is removed from ocs, trigger background job to destroy ticket_responders' do
      @user = create_dummy_customer
      @user.make_current
      Sidekiq::Testing.fake! do
        ocs_group = create_group(@account, { name: Faker::Name.name, ocs_schedule_id: 5 })
        create_ticket({status: 2}, ocs_group)
        Sidekiq::Worker.clear_all
        expect { ocs_group.update(ocs_schedule_id: nil) }.to change(Ticket::TicketRespondersDestroyWorker.jobs, :size).by(1)
        destroy_job = Ticket::TicketRespondersDestroyWorker.jobs[0]['args'][0]
        expect(destroy_job['object_id']).to eq(ocs_group.id)
        expect(destroy_job['object_name']).to eq(ocs_group.name)
      end
    end

    it 'when non ocs gets group deleted, should not trigger background job to destroy ticket_responders' do
      @user = create_dummy_customer
      @user.make_current
      Sidekiq::Testing.fake! do
        non_ocs_group = create_group(@account, { name: Faker::Name.name })
        create_ticket({status: 2}, non_ocs_group)
        Sidekiq::Worker.clear_all
        expect { non_ocs_group.destroy }.to change(Ticket::TicketRespondersDestroyWorker.jobs, :size).by(0)
      end
    end
  end

  context "excluded_agents" do
    before_all do
      @sd_agent_role = Role.find_by(name: 'IT Agent')
    end

    it 'should return account agents in single workspace mode during group create' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      test_agent = add_test_agent(@account, {role: @sd_agent_role.id })
      test_group = create_group(@account, {ticket_assign_type: 1, name: Faker::Name.name})
      actual_result = test_group.excluded_agents(@account).map(&:id)
      expect(actual_result).to include(test_agent.id)
    end

    it 'should return account agents in single workspace mode during group edit' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      test_agents = [add_test_agent(@account, {role: @sd_agent_role.id }).id, add_test_agent(@account, {role: @sd_agent_role.id }).id]
      test_group = create_group_with_agents(@account, { agent_list: [test_agents.first] })
      actual_result = test_group.excluded_agents(@account).map(&:id)
      expect(actual_result).to include(test_agents.last)
      expect(actual_result).not_to include(test_agents.first)
    end

    it 'should return workspace agents in multi workspace mode during group create' do
      allow(Account).to receive(:multi_workspace_mode?).and_return(true)
      test_workspace = create_workspaces({ state: Workspace::WORKSPACE_STATE[:active] })
      Workspace.reset_current
      test_agent = add_test_agent(@account, {role: @sd_agent_role.id })
      test_workspace.make_current
      workspace_agent = add_test_agent(@account, { workspace_info: [{ workspace_id: test_workspace.display_id, roles: [] }] })
      test_group = create_group(@account, { ticket_assign_type: 1, name: Faker::Name.name, workspace_id: test_workspace.display_id })
      actual_result = test_group.excluded_agents(@account).map(&:id)
      expect(actual_result).to include(workspace_agent.id)
      expect(actual_result).not_to include(test_agent.id)
    end

    it 'should return workspace agents in multi workspace mode during group edit' do
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      test_workspace = create_workspaces({ state: Workspace::WORKSPACE_STATE[:active] })
      Workspace.reset_current
      test_agent = add_test_agent(@account, {role: @sd_agent_role.id })
      test_workspace.make_current
      workspace_agents = [add_test_agent(@account, { workspace_info: [{ workspace_id: test_workspace.display_id, roles: [] }] }).id, add_test_agent(@account, { workspace_info: [{ workspace_id: test_workspace.display_id, roles: [] }] }).id]
      test_group = create_group_with_agents(@account, { workspace_id: test_workspace.display_id, agent_list: [workspace_agents.first] })
      actual_result = test_group.excluded_agents(@account).map(&:id)
      expect(actual_result).to include(workspace_agents.last)
      expect(actual_result).not_to include(workspace_agents.first)
      expect(actual_result).not_to include(test_agent.id)
    end
  end

  describe '.responder_groups' do
    context 'when esm account' do
      it 'returns only groups with ocs_schedule_id belonging to current Workspace' do

        ws1 = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] })
        ws2 = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] })
        ws1_ocs_group = ws1.groups.create(name: 'ocs group in ws1', ocs_schedule_id: Random.rand(1..1000))
        ws1_non_ocs_group = ws1.groups.create(name: 'non-ocs group in ws1', ocs_schedule_id: nil)
        ws2_ocs_group = ws2.groups.create(name: 'ocs group in ws2', ocs_schedule_id: Random.rand(1..1000))
        ws1.make_current
        responder_groups = Group.responder_groups
        expect(responder_groups).to include(ws1_ocs_group)
        expect(responder_groups).not_to include(ws1_non_ocs_group)
        expect(responder_groups).not_to include(ws2_ocs_group)
      end
    end

    context 'when esm account and global workspace' do
    end
  end

  it "create a group in primary workspace when ws id is not passed" do
    group = Group.create({name: Faker::Name.name})
    expect(group.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
  end

  context 'when account is in MSP mode', account_mode: :msp do
    it "create a group in global workspace when ws id is not passed" do
      group = Group.create({name: Faker::Name.name})
      expect(group.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
  end

  describe '#product_group_sync_enabled?' do
    let(:redis_key) { Redis::RedisKeys::AMS_PRODUCT_GROUP_SYNC_DISABLED }

    context 'when Redis key is set to enabled' do
      it 'returns true' do
        allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('enabled')
        expect(@group.send(:product_group_sync_enabled?)).to eq(true)
      end
    end

    context 'when temp feature flag is enabled' do
      it 'returns true' do
        allow(BaseRedis).to receive(:get_key).with(redis_key).and_return(nil)
        expect(@group.send(:product_group_sync_enabled?)).to eq(true)
      end
    end
  end

  context 'when product_group_sync_enabled? is true' do
    it 'calls sync_fid_product_group after save' do
      @group.sync_fid_product_group
    end

    it 'calls set_existing_agent_group_ids before save' do
      @group.set_existing_agent_group_ids
    end

    it 'calls delete_fid_product_group after destroy' do
      @group.delete_fid_product_group
    end
  end

  describe '#remove_associated_accesses' do
    before(:each) do
      @user = create_dummy_customer.make_current
      @category = create_category
      allow(User.current).to receive(:accessible_workspace_ids).and_return([@category.workspace_id])
    end

    def create_folder_with_group_access(group_ids)
      Solution::Folder.create!(
        name:        Faker::Name.name,
        visibility:  Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups],
        category_id: @category.id,
        group_folder_attributes: {
          group_ids:   group_ids,
          access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
        }
      )
    end

    context 'when group is destroyed' do
      context 'when solution group access type and group access Not more than one' do
        it 'destroys the helpdesk access' do
          group = Group.create({name: Faker::Name.name})
          folder = create_folder_with_group_access([group.id])
          group.destroy
          expect(folder.reload.group_folder).to be_nil
        end
      end

      context 'when solution group access type and group access is More than one' do
        it 'Does not destroy the helpdesk access' do
          group1 = Group.create({name: Faker::Name.name})
          group2 = Group.create({name: Faker::Name.name})
          folder = create_folder_with_group_access([group1.id, group2.id])
          group1.destroy
          expect(folder.reload.group_folder).not_to be_nil
        end
      end

      context 'when not solution group access' do
        it 'Does not destroy the helpdesk access' do
          group1 = Group.create({name: Faker::Name.name})
          folder = create_folder_with_group_access([group1.id])
          allow_any_instance_of(Helpdesk::Access).to receive(:solution_group_access?).and_return(false)
          group1.destroy
          expect(folder.reload.group_folder).not_to be_nil
        end
      end
    end
  end

  describe '#includes_agent?' do
    let(:group) { create_group(@account) }

    context 'when workspace_id is not passed' do
      context 'when agent is part of the group' do
        let!(:user) { add_agent(@account, { group_id: group.id }) }

        it 'returns true' do
          expect(group.includes_agent?(user.id)).to be_truthy
        end
      end

      context 'when agent is not part of the group' do
        let!(:user) { add_agent(@account) }

        it 'returns false' do
          expect(group.includes_agent?(user.id)).to be_falsey
        end
      end
    end

    context 'when workspace_id is passed' do
      let(:workspace_id) { group.workspace_id }

      context 'when agent is part of the group' do
        let!(:user) { add_agent(@account, { group_id: group.id }) }

        it 'returns true' do
          expect(group.includes_agent?(user.id, workspace_id)).to be_truthy
        end
      end

      context 'when agent is not part of the group' do
        let!(:user) { add_agent(@account) }

        it 'returns false' do
          expect(group.includes_agent?(user.id, workspace_id)).to be_falsey
        end
      end
    end
  end

  context 'restricted group ids cache invalidation' do
    let(:primary_workspace) { Workspace.primary_workspace }
    let(:account) { Account.current }

    before do
      account.clear_restricted_group_ids_from_cache
    end

    it 'should clear cache when a new restricted group is created' do
      # Populate cache with empty list
      account.restricted_group_ids_from_cache

      # Create restricted group - this triggers after_commit which clears cache on Account.current
      restricted_group = create_group(account, name: "Restricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      # Cache should be cleared and new fetch should include the group
      result = account.restricted_group_ids_from_cache
      expect(result).to include(restricted_group.id)
    end

    it 'should clear cache when restricted attribute changes from false to true' do
      non_restricted_group = create_group(account, name: "NonRestricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)

      # Populate cache without the group
      initial_result = account.restricted_group_ids_from_cache
      expect(initial_result).not_to include(non_restricted_group.id)

      # Update to restricted
      non_restricted_group.update!(restricted: true)

      # Cache should be cleared and new fetch should include the group
      result = account.restricted_group_ids_from_cache
      expect(result).to include(non_restricted_group.id)
    end

    it 'should clear cache when restricted attribute changes from true to false' do
      restricted_group = create_group(account, name: "Restricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      # Populate cache with the group
      initial_result = account.restricted_group_ids_from_cache
      expect(initial_result).to include(restricted_group.id)

      # Update to non-restricted
      restricted_group.update!(restricted: false)

      # Cache should be cleared and new fetch should not include the group
      result = account.restricted_group_ids_from_cache
      expect(result).not_to include(restricted_group.id)
    end

    it 'should clear cache when a restricted group is destroyed' do
      restricted_group = create_group(account, name: "Restricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)
      group_id = restricted_group.id

      # Populate cache with the group
      initial_result = account.restricted_group_ids_from_cache
      expect(initial_result).to include(group_id)

      # Destroy the group
      restricted_group.destroy

      # Cache should be cleared and new fetch should not include the group
      result = account.restricted_group_ids_from_cache
      expect(result).not_to include(group_id)
    end

    it 'should not clear cache when non-restricted group attributes change' do
      non_restricted_group = create_group(account, name: "NonRestricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)

      # Populate cache
      account.restricted_group_ids_from_cache

      # Update non-restricted attribute - should not trigger cache clear
      non_restricted_group.update!(name: "UpdatedName_#{Time.now.to_i}")

      # Verify cache still has the same memoized value (instance variable still set)
      expect(account.instance_variable_defined?(:@restricted_group_ids_from_cache)).to be true
    end

    it 'should invoke clear_restricted_group_ids_from_cache on Account.current when restricted group is updated' do
      restricted_group = create_group(account, name: "Restricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      # Ensure Account.current is set and expect the cache clear method to be called
      expect(Account.current).to receive(:clear_restricted_group_ids_from_cache).and_call_original

      # Update restricted attribute triggers the callback
      restricted_group.update!(restricted: false)
    end

    it 'should not clear cache for non-agent groups (CAB groups)' do
      # Create a CAB group (type: 'Itil::Cab') which is not an agent group
      cab_group = create_itil_cab(name: "CAB_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      # Populate cache
      initial_result = account.restricted_group_ids_from_cache

      # CAB groups should not be in the restricted group ids cache even if restricted=true
      expect(initial_result).not_to include(cab_group.id)

      # Set expectation before destroying - CAB groups should not trigger cache clear
      expect(account).not_to receive(:clear_restricted_group_ids_from_cache)
      cab_group.destroy
    end

    it 'should not raise error when Account.current is nil during group destruction' do
      restricted_group = create_group(account, name: "Restricted_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

      # Temporarily set Account.current to nil
      original_account = Account.current
      Account.instance_variable_set(:@current, nil)

      # Should not raise error due to safe navigation operator (&.)
      expect { restricted_group.destroy }.not_to raise_error

      # Restore Account.current
      Account.instance_variable_set(:@current, original_account)
    end
  end
end
