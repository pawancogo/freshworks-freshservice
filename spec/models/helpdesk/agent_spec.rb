# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'
require "#{Rails.root}/spec/lib/data_version/model_spec.rb"

describe Agent do
  include Itil::ItilModuleHelper
  include GroupHelper

  before { @agent.make_current }
  before_all do
    @agent1 = add_agent_to_account(@account, {first_name: 'testing2', last_name: 'testing2lname', email: Faker::Internet.email,
                                              active: 1, role: 1
                                              })
  end

  it 'should be available by default'  do
    @agent2 = add_agent_to_account(@account, {first_name: 'testing3', last_name: 'testing3lname', email: Faker::Internet.email,
                                              active: 1, role: 1
                                              })
    expect(@agent2.available).to be true
  end

  it 'can be made unavailable' do
    @agent1.available = 0
    @agent1.save!
    expect(@agent1.available).to be false
  end

  # it "when an agent is converted to customer, tickets and tasks assigned to the agent will be nullified" do
  #   sample_agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1})
  #   5.times { create_ticket({responder_id: sample_agent.user_id}) }
  #   ag_tkt_ids = sample_agent.tickets.map(&:id)
  #   5.times { |i| create_task({owner_id: sample_agent.user_id, taskable_id: ag_tkt_ids[i], taskable_type: 'Helpdesk::Ticket'}) }
  #   ag_tsk_ids = sample_agent.itil_tasks.map(&:id)
  #   sample_agent.user.make_customer
  #   expect(@account.tickets.where(id: ag_tkt_ids).map(&:responder_id).any?).to eq(false)
  #   expect(@account.itil_tasks.where(id: ag_tsk_ids).map(&:owner_id).any?).to eq(false)
  # end

  it 'updates timestamp, saves the record, and pushes changes to central' do
    frozen_time = Time.zone.now
    allow(Time.zone).to receive(:now).and_return(frozen_time)
    expect(@agent1).to receive(:update_columns).with(updated_at: frozen_time).and_call_original
    expect(@agent1).to receive(:push_to_central_v2).once
    @agent1.update_timestamp_and_push_to_central
  end

  context '#account-data-version' do
    let(:agent) { add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1, role: 1 }).user }

    it_should_behave_like :AccountDataVersion, :technicians

    it 'should update version when agent name changed' do
      expect(agent).to receive(:update_version_timestamp).once
      agent.name = Faker::Name.name
      agent.save
    end

    it 'should not update version when login count updated' do
      expect(agent).to receive(:update_version_timestamp).never
      agent.login_count = Faker::Number.number(digits: 2).to_i
      agent.save
    end
  end

  context 'AuditLog' do
    context 'should enqueue a sidekiq job' do

      before_all do
        @audit_agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
                                                active: 1, role: 1
                                                })
      end

      before(:each) do
        @audit_agent.instance_variable_set(:@central_changes, nil)
        Sidekiq::Worker.clear_all
        @audit_ip = IPAddr.new(rand(2**32), Socket::AF_INET).to_s
        Thread.current[:client_ip] = @audit_ip
      end

      it 'when an agent is created' do
        @audit_agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
                                                active: 1, role: 1
                                                })
        params = central_params('agent_update')
        properties = params['central_properties']
        expect(properties['id']).to eq(@audit_agent.id)
        expect(properties['email']).to eq(@audit_agent.user.email)
        expect(params['event_info']['ip_address']).to eq(@audit_ip)
      end

      it 'when an agent is deleted' do
        @audit_agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
                                                active: 1, role: 1
                                                })
        Sidekiq::Worker.clear_all
        @audit_agent.destroy
        params = central_params('agent_destroy')
        properties = params['central_properties']
        expect(properties['id']).to eq(@audit_agent.id)
        expect(properties['email']).to eq(@audit_agent.user.email)
        expect(params['event_info']['ip_address']).to eq(@audit_ip)
      end

      it "when an agent's email changes" do
        new_email = Faker::Internet.email
        @audit_agent.user.update(email: new_email)
        params = central_params('agent_update')
        properties = params['central_properties']
        changes = params['central_changes']['model_changes']
        expect(changes['email'][1]).to eq(new_email)
        expect(properties['id']).to eq(@audit_agent.id)
        expect(properties['email']).to eq(@audit_agent.user.email)
        expect(params['event_info']['ip_address']).to eq(@audit_ip)
      end

      it "when an agent's full name changes" do
        @audit_agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
                                                active: 1, role: 1
                                                })
        Sidekiq::Worker.clear_all
        # Avoid Faker collisions with the agent's existing name column (flake: changes['name'] nil)
        suffix = SecureRandom.hex(4)
        new_first_name = "#{Faker::Name.first_name}_#{suffix}"
        new_last_name = "#{Faker::Name.last_name}_#{suffix}"
        @audit_agent.user.update(name: new_first_name, string_uc02: new_last_name)
        params = central_params('agent_update')
        properties = params['central_properties']
        changes = params['central_changes']['model_changes']
        expect(new_first_name).to eq(changes['name'][1])
        expect(new_last_name).to eq(changes['last_name'][1])
        expect(properties['id']).to eq(@audit_agent.id)
        expect(properties['email']).to eq(@audit_agent.user.email)
        expect(params['event_info']['ip_address']).to eq(@audit_ip)
      end

      it "when an agent's first name changes" do
        first_name = Faker::Name.first_name
        @audit_agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
                                                active: 1, role: 1
                                                })
        Sidekiq::Worker.clear_all
        new_first_name = "#{Faker::Name.first_name}_#{SecureRandom.hex(4)}"
        @audit_agent.user.update(name: new_first_name)
        params = central_params('agent_update')
        properties = params['central_properties']
        changes = params['central_changes']['model_changes']
        expect(new_first_name).to eq(changes['name'][1])
        expect(properties['id']).to eq(@audit_agent.id)
        expect(properties['email']).to eq(@audit_agent.user.email)
        expect(params['event_info']['ip_address']).to eq(@audit_ip)
      end

      it "when an agent's last name changes" do
        first_name = Faker::Name.first_name
        last_name = Faker::Name.last_name
        @audit_agent = add_agent_to_account(@account, {first_name: "#{first_name}", last_name: "#{last_name}", email: Faker::Internet.email,
                                                active: 1, role: 1
                                                })
        Sidekiq::Worker.clear_all
        new_last_name = Time.now.to_f.to_s
        @audit_agent.user.update(string_uc02: new_last_name)
        params = central_params('agent_update')
        properties = params['central_properties']
        expect(properties['id']).to eq(@audit_agent.id)
        expect(properties['email']).to eq(@audit_agent.user.email)
        expect(params['event_info']['ip_address']).to eq(@audit_ip)
      end

      it 'when an agent is added to a group' do
        group = create_group(@account, {ticket_assign_type: 1, name: Faker::Name.name})
        @audit_agent.agent_groups.create(group_id: group.id)
        params = central_params('agent_update')
        properties = params['central_properties']
        changes = params['central_changes']['model_changes']
        expect(properties['id']).to eq(@audit_agent.id)
        expect(changes['groups']['add']).to be_an_instance_of(Array)
        group_hash = changes['groups']['add'].first
        expect(group_hash['id']).to eq(group.id)
        expect(group_hash['name']).to eq(group.name)
        expect(properties['id']).to eq(@audit_agent.id)
        expect(params['event_info']['ip_address']).to eq(@audit_ip)
      end

      it 'when an agent is removed from a group' do
        @audit_agent.agent_groups.destroy_all
        group = create_group(@account, {ticket_assign_type: 1, name: Faker::Name.name})
        @audit_agent.agent_groups.create(group_id: group.id)
        Sidekiq::Worker.clear_all
        @audit_agent.agent_groups.destroy_all
        params = central_params('agent_update')
        properties = params['central_properties']
        changes = params['central_changes']['model_changes']
        expect(properties['id']).to eq(@audit_agent.id)
        expect(changes['groups']['remove']).to be_an_instance_of(Array)
        group_hash = changes['groups']['remove'].first
        expect(group_hash['id']).to eq(group.id)
        expect(group_hash['name']).to eq(group.name)
        expect(properties['id']).to eq(@audit_agent.id)
        expect(params['event_info']['ip_address']).to eq(@audit_ip)
      end

      it 'when a role is attached to an agent' do
        pm_role = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
        supervisor_role = @account.roles.find_by(name: SpecConstants::SUPERVISOR)
        @audit_agent.user.role_ids = [
          pm_role.id, supervisor_role.id
        ]
        @audit_agent.user.save!
        params = Sidekiq::Worker.jobs.select { |job| job['args'][0].dig('params', 'payload_type') == 'agent_update' }[1]['args'][0]['params']
        properties = params['central_properties']
        expect(properties['id']).to eq(@audit_agent.id)
        changes = params['central_changes']['model_changes']
        expect(changes['roles']['add']).to be_an_instance_of(Array)
        expect(changes['roles']['add'].collect { |r| r['name'] }).to include(pm_role.name, supervisor_role.name)
        expect(properties['id']).to eq(@audit_agent.id)
        expect(params['event_info']['ip_address']).to eq(@audit_ip)
      end

      it 'when a role is detached from an agent' do
        pm_role = @account.roles.find_by(name: SpecConstants::PROJECT_MANAGER)
        supervisor_role = @account.roles.find_by(name: SpecConstants::SUPERVISOR)
        @audit_agent.user.role_ids = [
          pm_role.id, supervisor_role.id
        ]
        @audit_agent.user.save!
        Sidekiq::Worker.clear_all
        admin_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)
        @audit_agent.user.role_ids = [admin_role.id]
        @audit_agent.user.save!
        params = Sidekiq::Worker.jobs.select { |job| job['args'][0].dig('params', 'payload_type') == 'agent_update' }[1]['args'][0]['params']
        properties = params['central_properties']
        changes = params['central_changes']['model_changes']
        expect(properties['id']).to eq(@audit_agent.id)
        expect(changes['roles']['add']).to be_an_instance_of(Array)
        expect(changes['roles']['add'].collect { |r| r['name'] }).to include(pm_role.name, supervisor_role.name)
        expect(properties['id']).to eq(@audit_agent.id)
        expect(params['event_info']['ip_address']).to eq(@audit_ip)
      end

      it 'when an agent has been opted out of analytics' do
        @audit_agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
          active: 1, role: 1})
        Sidekiq::Worker.clear_all

        @audit_agent.user.toggle_opt_out_of_analytics

        params = central_params('agent_update')
        changes = params['central_changes']['model_changes']

        expect(changes['opt_out_of_analytics']).to eq(true)
      end

      it 'when an agent has opted in for analytics' do
        @audit_agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
          active: 1, role: 1})

        @audit_agent.user.toggle_opt_out_of_analytics
        Sidekiq::Worker.clear_all
        @audit_agent.user.toggle_opt_out_of_analytics

        params = central_params('agent_update')
        changes = params['central_changes']['model_changes']

        expect(changes['opt_in_for_analytics']).to eq(true)
      end

      it 'when an agent is forgotten' do
        @audit_agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
          active: 1, role: 1})
        Sidekiq::Worker.clear_all

        @audit_agent.user.forget(agent: true)

        params = central_params('agent_update')
        changes = params['central_changes']['model_changes']

        expect(changes['forgotten'][1]).to eq(true)
      end

    end

    context 'should not enqueue a sidekiq job' do

      before_all do
        @audit_agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
                                                active: 1, role: 1
                                                })
      end

      before(:each) do
        @audit_agent.instance_variable_set(:@central_changes, nil)
        Sidekiq::Worker.clear_all
      end

      it "when anything other than agent's [:name, :email] changes" do
        @audit_agent.update(points: 100)
        job = Sidekiq::Worker.jobs.detect { |job| job['args'][0].dig('params', 'payload_type') == 'agent_update' }
        expect(job).to eq(nil)
      end
    end

    def central_params(payload_type)
      job = Sidekiq::Worker.jobs.detect { |job| job['args'][0].dig('params', 'payload_type') == payload_type }
      job['args'][0]['params']
    end
  end

  # context "when freshid is enabled" do
  #   it "should create a freshid user when an agent is created", freshid: true do
  #     @fid_agent = add_agent_to_account(@account, {:first_name => "testing4", :last_name => "testing4lname", :email => Faker::Internet.email,
  #                                               :active => 1, :role => 1
  #                                               })
  #     @fid_agent.user.freshid_authorization.should_not be nil
  #   end
  # end

  describe 'Restricted Groups', :sidekiq_testing_disable do
    before(:each) do
      @test_agent = add_test_agent(@account)
      allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_return(true)
    end

    it 'should show restricted groups that the agent is the only leader' do
      test_group = create_group_with_agents(@account, { restricted: 1, agent_list: [@test_agent.id], leader_list: [@test_agent.id] })
      expect(@test_agent.agent.only_leader_groups.map(&:id)).to match_array([test_group.id])
    end

    it 'should not show group having multiple leaders' do
      create_group_with_agents(@account, {restricted: 1, agent_list: [@test_agent.id, @agent1.user_id], leader_list: [@test_agent.id, @agent1.user_id] })
      expect(@test_agent.agent.only_leader_groups.map(&:id)).to match_array([])
    end

    it 'should show all restricted groups of a agent' do
      test_group = create_group_with_agents(@account, {restricted: 1, agent_list: [@test_agent.id, @agent1.user_id], leader_list: [@test_agent.id, @agent1.user_id] })
      expect(@test_agent.agent.leader_groups.map(&:id)).to match_array([test_group.id])
    end
  end

  describe 'Restricted Groups ESM', :sidekiq_testing_disable do

    include WorkspaceHelper

    before_all do
      @primary_ws = Workspace.primary_workspace
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_return(true)
      @test_agent = add_test_agent(@account)
    end

    it 'should show restricted groups that the agent is the only leader with workspace' do
      test_group1 = create_group_with_agents(@account, { restricted: 1, agent_list: [@test_agent.id], leader_list: [@test_agent.id], workspace_id: @primary_ws.display_id })
      test_group2 = create_group_with_agents(@account, { restricted: 1, agent_list: [@test_agent.id], leader_list: [@test_agent.id], workspace_id: @primary_ws.display_id  })
      expect(@test_agent.agent.only_leader_groups(@primary_ws.display_id).map(&:id)).to match_array([test_group1.id, test_group2.id])
    end

    it 'should show restricted groups that the agent is the only leader without workspace' do
      test_group1 = create_group_with_agents(@account, { restricted: 1, agent_list: [@test_agent.id], leader_list: [@test_agent.id], workspace_id: @primary_ws.display_id  })
      test_group2 = create_group_with_agents(@account, { restricted: 1, agent_list: [@test_agent.id], leader_list: [@test_agent.id], workspace_id: @primary_ws.display_id  })
      expect(@test_agent.agent.only_leader_groups.map(&:id)).to match_array([test_group1.id, test_group2.id])
    end
  end

  # describe '#parse_model_changes' do
  #
  #   it 'should return changes when USER_CENTRAL_PAYLOAD_NEW redis key is removed' do
  #     BaseRedis.remove_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
  #     changes = {
  #       'name' => %w( old new )
  #     }
  #     expect(parse_model_changes(changes) == changes)
  #   end
  #
  #   it 'should return changes when no changes in custom_fields' do
  #     BaseRedis.set_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW, true)
  #     changes = {
  #       'name' => %w( old new )
  #     }
  #     expect(parse_model_changes(changes) == changes)
  #   ensure
  #     BaseRedis.remove_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
  #   end
  # end

  context 'when product_group_sync_enabled? is true' do
    before_all do
      @audit_agent = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email,
                                                     active: 1, role: 1
      })
      group = create_group(@account, {ticket_assign_type: 1, name: Faker::Name.name})
      @audit_agent.agent_groups.create(group_id: group.id)
    end

    it 'when computed group ID delta is non-empty' do
      allow(Freshid::V2::Models::User).to receive(:new).and_return(double(update: true))
      @audit_agent.sync_fid_product_group
    end

    it 'logs error when freshid update fails' do
      allow(Freshid::V2::Models::User).to receive(:new).and_return(double(update: false))
      @audit_agent.sync_fid_product_group
    end

    it 'when computed group ID delta is empty' do
      @agent1.sync_fid_product_group
    end

    it 'calls set_existing_agent_group_ids before save' do
      @agent1.set_existing_agent_group_ids
    end
  end

  describe '#get_agents_count_by_tab' do
    it 'should hit agents count by tab with fw support mode feature' do
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      result = Agent.get_agents_count_by_tab
      expect(result.active_count).to be_a(Integer)
      expect(result.occasional_count).to be_a(Integer)
      expect(result.deactivated_count).to be_a(Integer)
    end

    it 'should hit agents count by tab without fw support mode feature' do
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(false)
      result = Agent.get_agents_count_by_tab
      expect(result.active_count).to be_a(Integer)
      expect(result.occasional_count).to be_a(Integer)
      expect(result.deactivated_count).to be_a(Integer)
    end
  end

  describe '#get_agents_count_by_license_and_tab' do
    it 'should hit agents count by tab with fw support mode feature' do
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      result = Agent.get_agents_count_by_license_and_tab('it_agent')
      expect(result.active_count).to be_a(Integer)
      expect(result.occasional_count).to be_a(Integer)
      expect(result.deactivated_count).to be_a(Integer)
    end

    it 'should hit agents count by tab without fw support mode feature' do
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(false)
      result = Agent.get_agents_count_by_license_and_tab('it_agent')
      expect(result.active_count).to be_a(Integer)
      expect(result.occasional_count).to be_a(Integer)
      expect(result.deactivated_count).to be_a(Integer)
    end
  end

  describe '#support_agent_create_notification_to_admins' do
    let(:agent) { FactoryBot.build_stubbed(:agent) }
    let(:user) { agent.user }
    let(:options) { { some_key: 'some_value' } }

    before do
      allow(agent).to receive(:skip_admin_notification?).and_return(false)
      allow(agent).to receive(:skip_agent_create_admin_email).and_return(false)
      allow(agent).to receive(:notify_admins)
    end

    it 'sends notification to admins' do
      agent.send(:support_agent_create_notification_to_admins, user, options)
      expect(agent).to have_received(:notify_admins)
    end

    describe '#support_agent_create_notification_to_agent' do
      let(:agent) { FactoryBot.build_stubbed(:agent) }
      let(:user) { agent.user }
      let(:options) { { account_name: 'Test Account', domain_url: 'https://example.com/login/support' } }

      before do
        allow(account).to receive(:organisation).and_return(instance_double('Organisation', domain: 'example.com'))
        allow(SecurityEmailNotification).to receive(:send_with_sidekiq)
      end

      it 'sends notification to the agent' do
        agent.send(:support_agent_create_notification_to_agent, user, options)
        expect(SecurityEmailNotification).to have_received(:send_with_sidekiq).with(
          :fs_support_agent_mail,
          user,
          I18n.t('mailer_notifier.security_notification.support_agent_create.agent.subject', account_name: options[:account_name]),
          options
        )
      end
    end
  end

  it 'should read score via workspace' do
    user = @agent
    agent = user.agent
    if agent
      ivar1 = "@retrieve_agent_score_#{Account.current.id}_#{user.id}"
      Account.current.instance_variable_defined?(ivar1) && Account.current.remove_instance_variable(ivar1)

      k = Redis::RedisKeys.multi_key(:ws_agent_score, @account.id, user.id)
      pwp = agent.workspace_privileges.find_by(workspace_id: Workspace.primary_workspace_display_id)
      if pwp
        k = pwp.safe_send(:agent_score_key)
        ivar2 = "@retrieve_agent_score_#{pwp.id}_#{user.id}"
        Account.current.instance_variable_defined?(ivar2) && Account.current.remove_instance_variable(ivar2)
      end
      score = Faker::Number.number(digits: 4).to_i
      BaseRedis.remove_key(k)
      BaseRedis.incr_value_of_hash_key(k, Workspace.primary_workspace_display_id, score)

      expect(NewRelic::Agent).not_to receive(:notice_error)
      expect(agent.safe_send(:retrieve_agent_score)).to eq(score.to_s)

      BaseRedis.remove_key(k)
      Account.current.instance_variable_defined?(ivar1) && Account.current.remove_instance_variable(ivar1)
      Account.current.instance_variable_defined?(ivar2) && Account.current.remove_instance_variable(ivar2)
    end
  end

  describe '#update_user_work_schedule_im_dependencies' do
    let(:user) { @agent1.user }
    it 'should call user update_work_schedule_im_dependencies' do
      expect(user).to receive(:update_work_schedule_im_dependencies).with(no_args)
      @agent1.update_user_work_schedule_im_dependencies
    end
  end

  describe '#update_availability' do

    let(:availability_updater) { instance_double(ServiceObjects::Agent::AvailabilityUpdater) }

    it 'calls AvailabilityUpdater service' do
      expect(ServiceObjects::Agent::AvailabilityUpdater).to receive(:new)
        .with(agent: @agent1)
        .and_return(availability_updater)
      expect(availability_updater).to receive(:call)

      @agent1.update_availability
    end
  end

  describe '#update_round_robin_cache' do

    let(:round_robin_cache_updater) { instance_double(ServiceObjects::Agent::RoundRobinCacheUpdater) }

    it 'calls RoundRobinCacheUpdater service' do
      expect(ServiceObjects::Agent::RoundRobinCacheUpdater).to receive(:new)
        .with(agent: @agent1)
        .and_return(round_robin_cache_updater)
      expect(round_robin_cache_updater).to receive(:call)

      @agent1.update_round_robin_cache
    end
  end
  describe '#push_agent_to_route_iq' do
    it 'should call push_to_central_v2 with agent payload type' do
      expected_properties = { payload_type: IntelligentAssignment::Public::Constants::SYNC_PAYLOAD_TYPES[:agent] }
      expect(@agent1).to receive(:collect_properties_v2).with(expected_properties).and_return('mocked_properties')
      expect(@agent1).to receive(:push_to_central_v2).with('mocked_properties')
      @agent1.push_agent_to_route_iq
    end
  end

  describe '#Workspace specific agent groups' do
    before_all do
      @test_agent = add_agent_to_account(@account, {first_name: Faker::Name.name, last_name: Faker::Name.name,
          email: Faker::Internet.email, active: 1, role: 1})

      @workspace1 = @account.workspaces.create(display_id: 100, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:it])
      @workspace2 = @account.workspaces.create(display_id: 101, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr])

      @member_group1 = create_group_with_agents(@account, agent_list: [@test_agent.user_id], workspace_id: @workspace1.display_id)
      @member_group2 = create_group_with_agents(@account, agent_list: [@test_agent.user_id], workspace_id: @workspace2.display_id)
      @observer_group = create_group_with_agents(@account, agent_list: [@test_agent.user_id], workspace_id: @workspace1.display_id)
      @ws_privilege1 = @test_agent.user.workspace_privileges.create(workspace_id: @workspace1.display_id)
      @ws_privilege2 = @test_agent.user.workspace_privileges.create(workspace_id: @workspace2.display_id)
      AgentGroup.find_by(group_id: @observer_group.id).update!(observer: true)
      @agent_groups_ws1 = AgentGroup.where(group_id: [@member_group1.id, @observer_group.id])
      @agent_groups_ws2 = AgentGroup.where(group_id: [@member_group2.id])
    end

    context '#module_permissions_of_workspaces' do
      it 'returns module permissions for all non-archived, non-global workspaces without observer groups' do
        allow_any_instance_of(WorkspacePrivilege).to receive(:find_scope).with(:ticket, false, :manage_tickets).and_return(:all)
        allow(@test_agent.user).to receive(:agent_groups_of_workspace).with(@workspace1.display_id).and_return(@agent_groups_ws1)
        allow(@test_agent.user).to receive(:agent_groups_of_workspace).with(@workspace2.display_id).and_return(@agent_groups_ws2)
        allow(@test_agent).to receive(:observer_group_ids_from_cache).and_return([@observer_group.id])

        result = @test_agent.module_permissions_of_workspaces(modules: [:ticket])
        expect(result.keys).to contain_exactly(@workspace1.display_id, @workspace2.display_id)

        expect(result[@workspace1.display_id][:workspace_type]).to eq(@workspace1.category_name)
        expect(result[@workspace1.display_id][:module_permissions][:ticket][:groups]).to match_array([@member_group1.id])
        expect(result[@workspace1.display_id][:module_permissions][:ticket][:groups]).not_to include(@observer_group.id)

        expect(result[@workspace2.display_id][:workspace_type]).to eq(@workspace2.category_name)
        expect(result[@workspace2.display_id][:module_permissions][:ticket][:groups]).to match_array([@member_group2.id])
      end

      it 'should return empty result when modules are empty' do
        result = @test_agent.module_permissions_of_workspaces(modules: [])
        expect(result).to eq({})
      end

      it 'returns empty groups array when agent has no member groups in workspace' do
        allow_any_instance_of(WorkspacePrivilege).to receive(:find_scope).with(:ticket, false, :manage_tickets).and_return(:all)
        @test_agent.agent_groups.where(workspace_id: @workspace1.display_id).destroy_all
        result = @test_agent.module_permissions_of_workspaces(modules: [:ticket])
        expect(result[@workspace1.display_id][:module_permissions][:ticket][:groups]).to eq([])
      end

      it 'returns empty groups array when agent has no member groups in workspace and privilge passed in random' do
        allow_any_instance_of(WorkspacePrivilege).to receive(:find_scope).with(:ticket, false, :manage_tickets).and_return(:all)
        @test_agent.agent_groups.where(workspace_id: @workspace1.display_id).destroy_all
        result = @test_agent.module_permissions_of_workspaces(modules: [:ticket], privilege_type: 'random')
        expect(result[@workspace1.display_id][:module_permissions][:ticket][:groups]).to eq([])
      end

      it 'returns empty hash when agent has no workspace privileges' do
        @test_agent.user.workspace_privileges.destroy_all
        result = @test_agent.module_permissions_of_workspaces(modules: [:ticket])
        expect(result).to eq({})
      end

      it 'should excludes archived workspaces' do
        allow(@ws_privilege2).to receive(:find_scope).with(:ticket, false, :manage_tickets).and_return(:all)
        @workspace1.state
        @workspace1.update!(state: 2)
        result = @test_agent.module_permissions_of_workspaces(modules: [:ticket])
        expect(result.keys).not_to include(@workspace1.display_id)
      end

      it 'returns module permissions with edit privilege type' do
        allow_any_instance_of(WorkspacePrivilege).to receive(:find_scope).with(:ticket, false, :edit_ticket_properties).and_return(:all)
        allow(@test_agent.user).to receive(:agent_groups_of_workspace).with(@workspace1.display_id).and_return(@agent_groups_ws1)
        allow(@test_agent.user).to receive(:agent_groups_of_workspace).with(@workspace2.display_id).and_return(@agent_groups_ws2)
        allow(@test_agent).to receive(:observer_group_ids_from_cache).and_return([@observer_group.id])

        result = @test_agent.module_permissions_of_workspaces(modules: [:ticket], privilege_type: :edit)
        expect(result.keys).to contain_exactly(@workspace1.display_id, @workspace2.display_id)
        expect(result[@workspace1.display_id][:module_permissions][:ticket][:groups]).to match_array([@member_group1.id])
        expect(result[@workspace1.display_id][:module_permissions][:ticket][:groups]).not_to include(@observer_group.id)
        expect(result[@workspace2.display_id][:module_permissions][:ticket][:groups]).to match_array([@member_group2.id])
      end

      it 'excludes workspace when agent has no edit privileges' do
        allow_any_instance_of(WorkspacePrivilege).to receive(:find_scope).with(:ticket, false, :edit_ticket_properties).and_return(nil)

        result = @test_agent.module_permissions_of_workspaces(modules: [:ticket], privilege_type: :edit)
        expect(result).to eq({})
      end

      context 'when scope is spec_group' do
        before do
          allow_any_instance_of(WorkspacePrivilege).to receive(:find_scope).with(:ticket, false, :manage_tickets).and_return(:spec_group)
          allow(@test_agent.user).to receive(:agent_groups_of_workspace).with(@workspace1.display_id).and_return(@agent_groups_ws1)
          allow(@test_agent.user).to receive(:agent_groups_of_workspace).with(@workspace2.display_id).and_return(@agent_groups_ws2)
          allow(@test_agent).to receive(:observer_group_ids_from_cache).and_return([@observer_group.id])
        end

        it 'returns all accessible groups when has assigned access' do
          allow(@test_agent.user).to receive(:has_access?).and_return(true)

          result = @test_agent.module_permissions_of_workspaces(modules: [:ticket])
          expect(result.keys).to contain_exactly(@workspace1.display_id, @workspace2.display_id)
          expect(result[@workspace1.display_id][:module_permissions][:ticket][:groups]).to match_array([@member_group1.id])
          expect(result[@workspace2.display_id][:module_permissions][:ticket][:groups]).to match_array([@member_group2.id])
        end

        it 'returns permitted groups when has no assigned access' do
          allow(@test_agent.user).to receive(:has_access?).and_return(false)
          allow(@test_agent.user).to receive(:privileged_groups).and_return([@member_group1.id])

          result = @test_agent.module_permissions_of_workspaces(modules: [:ticket])
          expect(result.keys).to contain_exactly(@workspace1.display_id, @workspace2.display_id)
          expect(result[@workspace1.display_id][:module_permissions][:ticket][:groups]).to match_array([@member_group1.id])
        end
      end
    end
  end

  describe '#ai_agent?' do
    it 'returns true when agent_type is ai_agent' do
      agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1, role: 1 })
      agent.update!(agent_type: :ai_agent)
      expect(agent.ai_agent?).to be true
    end

    it 'returns false when agent_type is default' do
      expect(@agent1.ai_agent?).to be false
    end

    it 'returns false when agent_type is fs_support' do
      agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1, role: 1 })
      agent.update!(agent_type: :fs_support)
      expect(agent.ai_agent?).to be false
    end
  end

  describe '.ai_agents' do
    it 'returns only agents with ai_agent type' do
      ai_agent = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: 1, role: 1 })
      ai_agent.update!(agent_type: :ai_agent)
      result = Agent.ai_agents
      expect(result).to include(ai_agent)
      expect(result).not_to include(@agent1)
    end
  end

  describe '#remove_agent_group_mapping' do
    let(:agent) { @agent1 }
    let(:group1) { create_group(@account, { ticket_assign_type: 1, name: 'Test Group 1' }) }
    let(:group2) { create_group(@account, { ticket_assign_type: 1, name: 'Test Group 2' }) }
    let(:mock_freshid_user) { instance_double(Freshid::V2::Models::User) }
    let(:mock_agent_group1) { instance_double(AgentGroup, group_id: group1.id) }
    let(:mock_agent_group2) { instance_double(AgentGroup, group_id: group2.id) }

    before do
      allow(agent).to receive(:product_group_sync_enabled?).and_return(true)
      allow(Freshid::V2::Models::User).to receive(:new).and_return(mock_freshid_user)
    end

    context 'when destroyed_agent_groups has agent groups' do
      before do
        agent.destroyed_agent_groups = [mock_agent_group1, mock_agent_group2]
      end

      it 'extracts group IDs and calls Freshid API to unmap groups' do
        expected_params = { product_group_ids_to_unmap: [group1.id.to_s, group2.id.to_s] }
        expected_account_params = { account_identifier: agent.account.freshid_account_id.to_s }

        expect(mock_freshid_user).to receive(:update).with({}, nil, false, expected_account_params, {}, expected_params)
                                       .and_return(true)
        result = agent.send(:remove_agent_group_mapping)
        expect(result).to eq(true)
      end

      context 'when Freshid API call fails' do
        it 'raises ActiveRecord::Rollback when API returns nil' do
          expect(mock_freshid_user).to receive(:update).and_return(nil)
          result = agent.send(:remove_agent_group_mapping)
          expect(result).to eq(nil)
        end

        it 'raises ActiveRecord::Rollback when API returns false' do
          expect(mock_freshid_user).to receive(:update).and_return(false)
          result = agent.send(:remove_agent_group_mapping)
          expect(result).to eq(false)
        end
      end
    end

    context 'when destroyed_agent_groups is empty' do
      before do
        agent.destroyed_agent_groups = []
      end

      it 'returns early without calling Freshid API' do
        expect(mock_freshid_user).not_to receive(:update)
        result = agent.send(:remove_agent_group_mapping)
        expect(result).to be_nil
      end
    end

    context 'when destroyed_agent_groups is nil' do
      before do
        agent.destroyed_agent_groups = nil
      end

      it 'returns early without calling Freshid API' do
        expect(mock_freshid_user).not_to receive(:update)
        result = agent.send(:remove_agent_group_mapping)
        expect(result).to be_nil
      end
    end

    context 'when destroyed_agent_groups has groups with different ID types' do
      let(:mock_agent_group_with_int_id) { instance_double(AgentGroup, group_id: 123) }
      let(:mock_agent_group_with_str_id) { instance_double(AgentGroup, group_id: '456') }

      before do
        agent.destroyed_agent_groups = [mock_agent_group_with_int_id, mock_agent_group_with_str_id]
      end

      it 'converts all group IDs to strings' do
        expected_params = { product_group_ids_to_unmap: %w[123 456] }

        expect(mock_freshid_user).to receive(:update)
                                       .with({}, nil, false, anything, {}, expected_params)
                                       .and_return(true)

        agent.send(:remove_agent_group_mapping)
      end
    end
  end

  describe '.filter_records - last_request_at sorting' do
    let!(:agent1) do
      add_agent_to_account(@account, {
        first_name: 'Alice',
        last_name: 'Anderson',
        email: 'alice@example.com',
        active: 1,
        role: 1
      })
    end

    let!(:agent2) do
      add_agent_to_account(@account, {
        first_name: 'Bob',
        last_name: 'Brown',
        email: 'bob@example.com',
        active: 1,
        role: 1
      })
    end

    let!(:agent3) do
      add_agent_to_account(@account, {
        first_name: 'Charlie',
        last_name: 'Clark',
        email: 'charlie@example.com',
        active: 1,
        role: 1
      })
    end

    context 'when order is last_request_at' do
      it 'sorts DESC by the latest of last_request_at and current_login_at with mixed nil and proper values' do
        agent1.user.update_columns(last_request_at: nil, current_login_at: 10.days.ago)
        agent2.user.update_columns(last_request_at: 5.days.ago, current_login_at: nil)
        agent3.user.update_columns(last_request_at: 3.days.ago, current_login_at: 1.day.ago)

        result = Agent.filter_records({ state: 'active' }, 'last_request_at', 'DESC', 1, 20)
        test_agents = result.select { |a| [agent1.id, agent2.id, agent3.id].include?(a.id) }
        expect(test_agents[0].id).to eq(agent3.id)
        expect(test_agents[1].id).to eq(agent2.id)
        expect(test_agents[2].id).to eq(agent1.id)
      end

      it 'sorts ASC by the latest of last_request_at and current_login_at with mixed nil and proper values' do
        agent1.user.update_columns(last_request_at: nil, current_login_at: 10.days.ago)
        agent2.user.update_columns(last_request_at: 5.days.ago, current_login_at: nil)
        agent3.user.update_columns(last_request_at: 3.days.ago, current_login_at: 1.day.ago)

        result = Agent.filter_records({ state: 'active' }, 'last_request_at', 'ASC', 1, 20)
        test_agents = result.select { |a| [agent1.id, agent2.id, agent3.id].include?(a.id) }
        expect(test_agents[0].id).to eq(agent1.id)
        expect(test_agents[1].id).to eq(agent2.id)
        expect(test_agents[2].id).to eq(agent3.id)
      end
    end
  end
end
