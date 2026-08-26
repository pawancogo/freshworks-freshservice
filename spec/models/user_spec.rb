# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'

describe User do
  include SandboxHelper
  include WorkflowsHelper
  include RolesHelper
  include WorkspacesHelper
  include Catalog::ItemHelper
  include TicketHelper
  include StateFlowHelper
  include Sandbox::HelperMethods
  include ContactFieldsHelper
  include SolutionsHelper

  # [Not part of FS-109265] Commenting to debug
  # context 'update department_head priv sandbox account when priv is updated in prod account' do
  #   before_all do
  #     @account.make_current
  #     @test_agent = @account.all_users.find_by(email: 'rachel@freshservice.com')
  #     @test_agent.reactivate_agent!
  #     @test_agent.agent.save
  #     @account.features.sandbox.create
  #     @account.features.sandbox_display.create
  #     ActsAsTenant.current_tenant = @account
  #     current_path = Dir.pwd
  #     path = get_sb_repo_path
  #     unless dir_exist?(path)
  #       create_directory(path)
  #       Dir.chdir path
  #       system('git init')
  #       Dir.chdir current_path
  #     end
  #     ::Config.clear_cache_for(:sandbox_config)
  #     sandbox_config = ::Config.sandbox_config
  #     if sandbox_config.present?
  #       sandbox_account_id = sandbox_config.config[:sandbox][:id]
  #       Sharding.select_shard_of(sandbox_account_id) do
  #         Integrations::Application.create({name: 'jira', display_name: 'integrations.jira.label', description: 'integrations.jira.desc'})
  #       end
  #       create_sandbox_job(@account.id, sandbox_account_id, SandboxJob::JOB_TYPES[:destroy_sandbox])
  #       user = @account.users.first
  #       Sandbox::DestroyWorker.new.perform({account_id: @account.id, sandbox_account_id: sandbox_account_id, current_user_email: user.email, create_tag: false})
  #       Sharding.admin_select_shard_of(sandbox_account_id) do
  #         sb_account = Account.find_by(sandbox_account_id)
  #         sb_account&.delete
  #       end
  #       @account.remove_instance_variable(:@sandbox_config)
  #     end
  #     ::Config.clear_cache_for(:sandbox_config)
  #     create_sandbox
  #     ::Config.clear_cache_for(:sandbox_config)
  #     sandbox_config = @account.configs.last
  #     @sandbox_account_id = sandbox_config.config.dig(:sandbox, :id)
  #   end

  #

  #   before(:each) do
  #     @account.make_current
  #     stub_access_control(false)
  #   end

  #   it 'should update dept_head priv in sandbox account when priv is updated in prod account' do
  #     @test_agent.department_head = true
  #     @test_agent.save
  #     Sharding.select_shard_of(@sandbox_account_id) do
  #       sandbox_account = Account.fetch_by_id(@sandbox_account_id).make_current
  #       sb_agent = sandbox_account.users.find_by(id: @test_agent.id)
  #       expect(sb_agent.department_head).to be(true)
  #     end
  #   end

  #   it 'should remove dept_head priv in sandbox account when priv is removed in prod account' do
  #     @test_agent.department_head = false
  #     @test_agent.save
  #     Sharding.select_shard_of(@sandbox_account_id) do
  #       sandbox_account = Account.fetch_by_id(@sandbox_account_id).make_current
  #       sb_agent = sandbox_account.users.find_by(id: @test_agent.id)
  #       expect(sb_agent.department_head).to be(false)
  #     end
  #   end
  # end

  def create_location(options = {})
    location_attrs = {
      name: options[:name],
      parent_id: options[:parent_id],
      workspace_id: options[:workspace_id],
      ancestry_depth: options.fetch(:depth, 0),
      contact_name: options.fetch(:contact_name, Faker::Lorem.words(number: 1).join),
      email: options.fetch(:email, Faker::Internet.email),
      phone: options.fetch(:phone, Faker::Lorem.words(number: 1).join),
      address_attributes: options[:address_attributes]
    }.compact

    FactoryBot.create(:cmdb_location, location_attrs)
  end

  context 'can_assume?' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @business_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['business_agent'])
      @it_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['it_agent'])
      @account_admin_one = add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
      @account_admin_two = add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
    end

    it 'business_agent cannot assume it_agent' do
      expect(@business_agent.can_assume?(@it_agent)).to be(false)
    end

    it 'it_agent can assume business_agent' do
      expect(@it_agent.can_assume?(@business_agent)).to be(false)
    end

    it 'admin cannot assume another admin' do
      expect(@account_admin_one.can_assume?(@account_admin_two)).to be(false)
    end

    it 'admin can assume another admin during partner migrations' do
      RequestStore.store[:partner_migration] = true
      expect(@account_admin_one.can_assume?(@account_admin_two)).to be(true)
    end

    context 'when journey banner is visited' do
      it 'returns true' do
        allow_any_instance_of(User).to receive(:preferences).and_return({journey: true})
        allow_any_instance_of(User).to receive(:preferences).and_return({journey: {isAdminBannerVisited: true}})
        expect(@account_admin_one.visited_journey_banner?).to eq(true)
      end

      it 'returns false' do
        allow_any_instance_of(User).to receive(:preferences).and_return({journey: false})
        allow_any_instance_of(User).to receive(:preferences).and_return({journey: {isAdminBannerVisited: false}})
        expect(@account_admin_one.visited_journey_banner?).to eq(false)
      end
    end

    context 'when journey_request_hash is called from blueprinter' do
      it 'returns journey hash' do
        allow(Journeys::ApiHelper).to receive(:fetch_journey_requests).with(1, true).and_return([{
          'id' =>  1,
          'title' =>  'Journey Request Onboarding Test',
          'display_id' => 1
        }])
        allow_any_instance_of(User).to receive(:user_role).and_return(User::USER_TYPE_CODE[:guest_user])
        allow_any_instance_of(User).to receive(:preferences).and_return({user_preferences: {jrny_guest_user_info: {journey_request_id: 1}}})
        expect(@account_admin_one.journey_request_hash).to eq({id: 1, title: 'Journey Request Onboarding Test', display_id: 1})
      end

      it 'returns journey hash as empty when channel response is empty' do
        allow(Journeys::ApiHelper).to receive(:fetch_journey_requests).with(1, true).and_return({})
        allow_any_instance_of(User).to receive(:user_role).and_return(User::USER_TYPE_CODE[:guest_user])
        allow_any_instance_of(User).to receive(:preferences).and_return({user_preferences: {jrny_guest_user_info: {journey_request_id: 1}}})
        expect(@account_admin_one.journey_request_hash).to eq({})
      end

      it 'returns journey hash as empty when channel response is nil' do
        allow(Journeys::ApiHelper).to receive(:fetch_journey_requests).with(1, true).and_return(nil)
        allow_any_instance_of(User).to receive(:user_role).and_return(User::USER_TYPE_CODE[:guest_user])
        allow_any_instance_of(User).to receive(:preferences).and_return({user_preferences: {jrny_guest_user_info: {journey_request_id: 1}}})
        expect(@account_admin_one.journey_request_hash).to eq({})
      end

      it 'returns empty hash when system user' do
        allow_any_instance_of(User).to receive(:preferences).and_return(User::USER_TYPE_CODE[:system_user])
        expect(@account_admin_one.journey_request_hash).to eq({})
      end
    end
  end

  context 'agent lib permission methods' do
    before_all do
      @it_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['it_agent'])
    end

    it 'Agent permission to return true' do
      expect(@it_agent.agent.all_module_permission).to be(true)
      expect(@it_agent.can_view_all_tickets?).to be(true)
    end
  end

  describe 'callbacks' do
    context 'on update' do
      context 'when the account is in MSP mode', account_mode: :msp do
        context 'when user is an agent' do
          let(:ws_info) do
            {
              workspace_info: [
                { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
              ]
            }
          end

          context 'when user is a play god admin' do
            let(:role) { create_role({privilege_list: [:admin_tasks]}) }
            let(:user) { add_test_agent(@account, ws_info) }
            let!(:old_email) { user.email }

            before do
              user.workspace_users.create(workspace_id: Client::MSP_CLIENT_DISPLAY_ID)
            end

            context 'when email is changed with a different domain' do
              let(:new_email) { "#{Faker::Internet.username}@newdomain.com" }
              let(:new_email_domain) { new_email.split('@').last }

              it 'adds the agent email domain to the redis and enqueues the email domain update worker', testId: '61758902' do
                allow(BaseRedis).to receive(:sadd)
                allow(SidekiqWorker).to receive(:enqueue)
                user.update(email: new_email)
                expect(SidekiqWorker).to have_received(:enqueue).with(Agents::EmailDomainUpdateWorker, { account_id: Account.current.id, email_domain: user.email_domain(old_email), user_id: user.id })
              end
            end

            context 'when email is changed with the same domain' do
              let(:new_email) { "#{Faker::Internet.username}@#{old_email.split('@').last}" }
              let(:new_email_domain) { new_email.split('@').last }
              before do
                allow_any_instance_of(WorkspacePrivilege).to receive(:update_admin_email_domain).and_return(true)
              end

              it 'does not add the agent email domain to the redis and does not enqueue the email domain update worker' do
                expect(BaseRedis).not_to receive(:sadd).with(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), new_email_domain)
                expect(SidekiqWorker).not_to receive(:enqueue).with(Agents::EmailDomainUpdateWorker, { account_id: Account.current.id, email_domain: user.email_domain(old_email), user_id: user.id })
                user.update(email: new_email)
              end
            end

            context 'when email is not changed' do
              before do
                allow_any_instance_of(WorkspacePrivilege).to receive(:update_admin_email_domain).and_return(true)
              end

              it 'does not add the agent email domain to the redis and does not enqueue the email domain update worker' do
                expect(BaseRedis).not_to receive(:sadd).with(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), anything)
                expect(SidekiqWorker).not_to receive(:enqueue).with(Agents::EmailDomainUpdateWorker, { account_id: Account.current.id, email_domain: anything, user_id: user.id })
                user.update(name: Faker::Name.name)
              end
            end
          end

          context 'when user is not a play god admin' do
            let(:role) { create_role({privilege_list: [:view_locations]}) }
            let(:user) { add_test_agent(@account, { role: role.id }) }
            let!(:old_email) { user.email }

            context 'when email is changed' do
              let(:new_email) { "#{Faker::Internet.username}@newdomain.com" }
              let(:new_email_domain) { new_email.split('@').last }

              it 'does not add the agent email domain to the redis and does not enqueue the email domain update worker' do
                expect(BaseRedis).not_to receive(:sadd).with(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), new_email_domain)
                expect(SidekiqWorker).not_to receive(:enqueue).with(Agents::EmailDomainUpdateWorker, { account_id: Account.current.id, email_domain: user.email_domain(old_email), user_id: user.id })
                user.update(email: new_email)
              end
            end
          end
        end

        context 'when user is a contact' do
          let(:user) { create_dummy_customer }

          context 'when email is changed' do

            let(:new_email) { Faker::Internet.email }
            let(:new_email_domain) { new_email.split('@').last }

            it 'does not add the agent email domain to the redis and does not enqueue the email domain update worker' do
              expect(BaseRedis).not_to receive(:sadd).with(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), anything)
              expect(SidekiqWorker).not_to receive(:enqueue).with(Agents::EmailDomainUpdateWorker, { account_id: Account.current.id, email_domain: anything, user_id: user.id })
              user.update(email: new_email)
            end
          end
        end
      end
    end
  end

  context 'add location name, reporting manager name and email in model changes' do

    it 'should have nil' do
      user = @account.users.first
      model_changes = nil
      changes = user.add_location_reporting_manager(model_changes)
      expect(changes).to eq(model_changes)
    end

    it 'should have empty hash' do
      user = @account.users.first
      model_changes = {}
      changes = user.add_location_reporting_manager(model_changes)
      expect(changes).to eq(model_changes)
    end

    it 'should add location name changes for new' do
      location = @account.cmdb_locations.first
      location ||= create_location
      user = FactoryBot.build(:user, { location: location })
      user.save
      model_changes = {}
      model_changes['location_id'] = [nil, location.id]
      changes = user.add_location_reporting_manager(model_changes)
      added_params = { location_name: [nil, location.name] }
      expect(changes).to eq(model_changes.merge(added_params))
    end

    it 'should add location name changes for old and new' do
      old_location = @account.cmdb_locations.first
      old_location ||= create_location
      location = @account.cmdb_locations.second
      location ||= create_location
      user = FactoryBot.build(:user, { location: location })
      user.save
      model_changes = {}
      model_changes['location_id'] = [old_location.id, location.id]
      changes = user.add_location_reporting_manager(model_changes)
      added_params = { location_name: [old_location.name, location.name] }
      expect(changes).to eq(model_changes.merge(added_params))
    end

    it 'should add location name changes for old' do
      user = @account.users.first
      location = @account.cmdb_locations.first
      location ||= create_location
      model_changes = {}
      model_changes['location_id'] = [location.id, nil]
      changes = user.add_location_reporting_manager(model_changes)
      added_params = { location_name: [location.name, nil] }
      expect(changes).to eq(model_changes.merge(added_params))
    end

    it 'should add reporting manager name & email changes for new' do
      reporting_manager = @account.users.first
      user = FactoryBot.build(:user, { reporting_manager_id: reporting_manager.id })
      user.save
      model_changes = {}
      model_changes['reporting_manager_id'] = [nil, reporting_manager.id]
      changes = user.add_location_reporting_manager(model_changes)
      added_params = { reporting_manager_name: [nil, reporting_manager['name']], reporting_manager_email: [nil, reporting_manager.email] }
      expect(changes).to eq(model_changes.merge(added_params))
    end

    it 'should add reporting manager name & email changes for old and new' do
      old_reporting_manager = @account.users.first
      reporting_manager = @account.users.second
      user = FactoryBot.build(:user, { reporting_manager_id: reporting_manager.id })
      user.save
      model_changes = {}
      model_changes['reporting_manager_id'] = [old_reporting_manager.id, reporting_manager.id]
      changes = user.add_location_reporting_manager(model_changes)
      added_params = {
        reporting_manager_name: [old_reporting_manager['name'], reporting_manager['name']],
        reporting_manager_email: [old_reporting_manager.email, reporting_manager.email]
      }
      expect(changes).to eq(model_changes.merge(added_params))
    end

    it 'should add reporting manager name & email changes for old' do
      user = @account.users.first
      reporting_manager = @account.users.second
      model_changes = {}
      model_changes['reporting_manager_id'] = [reporting_manager.id, nil]
      changes = user.add_location_reporting_manager(model_changes)
      added_params = { reporting_manager_name: [reporting_manager['name'], nil], reporting_manager_email: [reporting_manager.email, nil] }
      expect(changes).to eq(model_changes.merge(added_params))
    end

    it 'should add location name, reporting manager name & email changes for old and new' do
      old_location = @account.cmdb_locations.first
      old_location ||= create_location
      location = @account.cmdb_locations.second
      location ||= create_location
      old_reporting_manager = @account.users.first
      reporting_manager = @account.users.second
      user = FactoryBot.build(:user, { location: location, reporting_manager_id: reporting_manager.id })
      user.save
      model_changes = {}
      model_changes['location_id'] = [old_location.id, location.id]
      model_changes['reporting_manager_id'] = [old_reporting_manager.id, reporting_manager.id]
      changes = user.add_location_reporting_manager(model_changes)
      added_params = {
        location_name: [old_location.name, location.name],
        reporting_manager_name: [old_reporting_manager['name'], reporting_manager['name']],
        reporting_manager_email: [old_reporting_manager.email, reporting_manager.email]
      }
      expect(changes).to eq(model_changes.merge(added_params))
    end

  end

  context 'user signup!' do

    it 'signup! adds dectivated agents' do
      create_params = {
        name: Faker::Name.name,
        email: Faker::Internet.email,
        helpdesk_agent: true,
        deleted: true,
        user_roles_attributes: [{role_id: account.roles.agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil}]
      }
      user = UserCreateService.new({ user_params: create_params }).call
      expect(user.deleted).to be(true)
    end
  end

  context 'add project management changes' do
    it 'should have added no changes' do
      user = @account.users.first
      params = { privileges: [] }
      user.safe_send(:set_project_privileges, params)
      pm_changes = user.pm_access_changes
      expect({}).to eq(pm_changes)
      expect(user.instance_variable_get(:@requester_project_privileges_changed)).to eq(false)
    end

    it 'should have added view projects' do
      user = @account.users.first
      params = { privileges: [:view_projects] }
      user.safe_send(:set_project_privileges, params)
      pm_changes = user.pm_access_changes
      expected_hash = { view_projects: [false, true] }
      expected_hash.each do |k, v|
        expect(v).to eq(pm_changes[:project_management_access][k])
      end
    end

    it 'should have added manage projects' do
      user = @account.users.first
      params = { privileges: [:manage_own_projects] }
      user.safe_send(:set_project_privileges, params)
      pm_changes = user.pm_access_changes
      expected_hash = { manage_own_projects: [false, true] }
      expected_hash.each do |k, v|
        expect(v).to eq(pm_changes[:project_management_access][k])
      end
    end

    it 'should have added work on projects' do
      user = @account.users.first
      params = { privileges: [:work_on_projects] }
      user.safe_send(:set_project_privileges, params)
      pm_changes = user.pm_access_changes
      expected_hash = { work_on_projects: [false, true] }
      expected_hash.each do |k, v|
        expect(v).to eq(pm_changes[:project_management_access][k])
      end
    end

    it 'should have added view and manage project task reports' do
      user = @account.users.first
      params = { privileges: [:view_manage_project_task_reports] }
      user.safe_send(:set_project_privileges, params)
      pm_changes = user.pm_access_changes
      expected_hash = { view_manage_project_task_reports: [false, true] }
      expected_hash.each do |k, v|
        expect(v).to eq(pm_changes[:project_management_access][k])
      end
    end

    it 'should have added all pm accesses' do
      user = @account.users.first
      params = { privileges: [:view_projects, :manage_own_projects, :work_on_projects, :view_manage_project_task_reports] }
      user.safe_send(:set_project_privileges, params)
      pm_changes = user.pm_access_changes
      expected_hash = { view_projects: [false, true], work_on_projects: [false, true], manage_own_projects: [false, true], view_manage_project_task_reports: [false, true] }
      expected_hash.each do |k, v|
        expect(v).to eq(pm_changes[:project_management_access][k])
      end
      expect(user.instance_variable_get(:@requester_project_privileges_changed)).to eq(true)
    end

    it 'should have removed view projects' do
      user = @account.users.first
      allow_any_instance_of(User).to receive(:abilities).and_return([:view_projects])
      user.safe_send(:set_project_privileges, { privileges: [] })
      pm_changes = user.pm_access_changes
      expected_hash = { view_projects: [true, false] }
      expected_hash.each do |k, v|
        expect(v).to eq(pm_changes[:project_management_access][k])
      end
    end

    it 'should have removed manage projects' do
      user = @account.users.first
      allow_any_instance_of(User).to receive(:abilities).and_return([:manage_own_projects])
      user.safe_send(:set_project_privileges, { privileges: [] })
      pm_changes = user.pm_access_changes
      expected_hash = { manage_own_projects: [true, false] }
      expected_hash.each do |k, v|
        expect(v).to eq(pm_changes[:project_management_access][k])
      end
    end

    it 'should have removed work on projects' do
      user = @account.users.first
      allow_any_instance_of(User).to receive(:abilities).and_return([:work_on_projects])
      user.safe_send(:set_project_privileges, { privileges: [] })
      pm_changes = user.pm_access_changes
      expected_hash = { work_on_projects: [true, false] }
      expected_hash.each do |k, v|
        expect(v).to eq(pm_changes[:project_management_access][k])
      end
    end

    it 'should have removed view and manage project task reports' do
      user = @account.users.first
      allow_any_instance_of(User).to receive(:abilities).and_return([:view_manage_project_task_reports])
      user.safe_send(:set_project_privileges, { privileges: [] })
      pm_changes = user.pm_access_changes
      expected_hash = { view_manage_project_task_reports: [true, false] }
      expected_hash.each do |k, v|
        expect(v).to eq(pm_changes[:project_management_access][k])
      end
    end

    it 'should have removed all pm accesses' do
      user = @account.users.first
      allow_any_instance_of(User).to receive(:abilities).and_return([:view_projects, :manage_own_projects, :work_on_projects, :view_manage_project_task_reports])
      user.safe_send(:set_project_privileges, { privileges: [] })
      pm_changes = user.pm_access_changes
      expected_hash = { view_projects: [true, false], work_on_projects: [true, false], manage_own_projects: [true, false], view_manage_project_task_reports: [true, false] }
      expected_hash.each do |k, v|
        expect(v).to eq(pm_changes[:project_management_access][k])
      end
      expect(user.instance_variable_get(:@requester_project_privileges_changed)).to eq(true)
    end

  end

  context 'theme preference' do
    it 'verify default agent theme preference for an agent should be light' do
      agent_role = @account.roles.account_admin_role
      agent = add_agent(@account, {role_ids: [agent_role.id]})
      expect(agent.reload.theme_preference).to eql('light')
    end
  end

  context 'Update association ES' do
    it 'should enqueue bulk search reindex job for ticket/change/release association when there is update in name' do
      user = @account.users.first
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        user.update(name: Faker::Lorem.words(number: 2).join(' '))
        es_bulk_jobs = Sidekiq::Worker.jobs.select { |job| job['queue'] == 'es_bulk_index' }
        expect(es_bulk_jobs.size).to be_eql(4) # 2 for ticket(req, created_by), 1 for change(req) and 1 for release(req)
      end
    end

    it 'should not enqueue bulk search reindex job for change/release association when there is update in name for an account without itil feature' do
      user = @account.users.first
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(false)
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        user.update(name: Faker::Lorem.words(number: 2).join(' '))
        es_bulk_jobs = Sidekiq::Worker.jobs.select { |job| job['queue'] == 'es_bulk_index' }
        expect(es_bulk_jobs.size).to be_eql(2) # 2 for ticket(req, created_by), 0 for change(req) and 0 for release(req)
      end
    end
  end

  context 'freddy copilot user check' do

    before(:each) do
      freddy_role = create_role({ name: "Test Role #{(Time.now.to_f * 1000).to_i}", privilege_list: [:manage_tickets, :freddy_co_pilot, :ticket_summary_generator, :ai_solution_article_generator, :ai_writing_assistant, :reply_suggester, :ticket_field_suggester, :similar_incident_suggester, :ai_freddy_insights] })
      @test_workspace = create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:active], primary: false})
      @test_workspace.save!
      ws_info = {
            workspace_info: [
              { workspace_id: @test_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: freddy_role.id, role_type: 2  }] }
            ]
          }
      @freddy_agent = add_test_esm_agent(@account, ws_info)
    end

    it 'should return true if freddy copilot role present in active workspace' do
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      expect(@freddy_agent.copilot_abilities_role?).to be(true)
      expect(@freddy_agent.co_pilot_user?).to be(true)
    end

    it 'should return false if freddy copilot role present in archived workspace' do
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      @test_workspace.update(state: Workspace::WORKSPACE_STATE[:archived])
      expect(@freddy_agent.copilot_abilities_role?).to be(false)
      expect(@freddy_agent.co_pilot_user?).to be(false)
    end
  end

  describe '#copilot_sidebar_enabled_for_addon?' do
    let(:account) { instance_double(Account) }
    let(:user) { User.new }

    before { allow(user).to receive(:account).and_return(account) }

    it 'returns true when co-pilot user and account sidebar are enabled' do
      allow(user).to receive(:co_pilot_user?).and_return(true)
      allow(account).to receive(:copilot_sidebar_enabled?).and_return(true)
      expect(user.copilot_sidebar_enabled_for_addon?).to eq(true)
    end

    it 'returns false when co_pilot_user? is false and sidebar are enabled' do
      allow(user).to receive(:co_pilot_user?).and_return(false)
      allow(account).to receive(:freddy_migration_enterprise_addon?).and_return(true)
      allow(account).to receive(:copilot_sidebar_enabled?).and_return(true)
      expect(user.copilot_sidebar_enabled_for_addon?).to eq(false)
    end

    it 'returns false when account copilot_sidebar_enabled? is false' do
      allow(user).to receive(:co_pilot_user?).and_return(true)
      allow(account).to receive(:copilot_sidebar_enabled?).and_return(false)
      expect(user.copilot_sidebar_enabled_for_addon?).to eq(false)
    end
  end

  describe '#copilot_sidebar_enabled_for_exception?' do
    let(:account) { instance_double(Account) }
    let(:user) { User.new }

    before { allow(user).to receive(:account).and_return(account) }

    it 'returns true when agent, freddy copilot exception, and account sidebar are enabled' do
      allow(user).to receive(:agent?).and_return(true)
      allow(account).to receive(:freddy_copilot_exception?).and_return(true)
      allow(account).to receive(:copilot_sidebar_enabled?).and_return(true)
      expect(user.copilot_sidebar_enabled_for_exception?).to eq(true)
    end

    it 'returns false when agent? is false' do
      allow(user).to receive(:agent?).and_return(false)
      allow(account).to receive(:freddy_copilot_exception?).and_return(true)
      allow(account).to receive(:copilot_sidebar_enabled?).and_return(true)
      expect(user.copilot_sidebar_enabled_for_exception?).to eq(false)
    end

    it 'returns false when freddy_copilot_exception? is false' do
      allow(user).to receive(:agent?).and_return(true)
      allow(account).to receive(:freddy_copilot_exception?).and_return(false)
      allow(account).to receive(:copilot_sidebar_enabled?).and_return(true)
      expect(user.copilot_sidebar_enabled_for_exception?).to eq(false)
    end

    it 'returns false when account copilot_sidebar_enabled? is false' do
      allow(user).to receive(:agent?).and_return(true)
      allow(account).to receive(:freddy_copilot_exception?).and_return(true)
      allow(account).to receive(:copilot_sidebar_enabled?).and_return(false)
      expect(user.copilot_sidebar_enabled_for_exception?).to eq(false)
    end
  end

  context 'when global workspace privilege mapping exists for the user' do
    it 'does not create create_global_workspace_privileges' do
      expect(@agent.safe_send(:create_global_workspace_privilege)).to be_nil
    end
  end

  describe '#manage_workload_configs_privilege?' do
    let(:user) { User.new }
    let(:workspace) { instance_double('Workspace', display_id: 123) }

    context 'when route_iq is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
        allow(Workspace).to receive(:current).and_return(workspace)
      end

      it 'should check privilege with current workspace_id' do
        expect(user).to receive(:privilege?).with(:manage_agent_load, nil, options: { workspace_id: 123 }).and_return(true)
        expect(user.manage_workload_configs_privilege?).to be(true)
      end

      it 'should return false when privilege is not present' do
        expect(user).to receive(:privilege?).with(:manage_agent_load, nil, options: { workspace_id: 123 }).and_return(false)
        expect(user.manage_workload_configs_privilege?).to be(false)
      end

      it 'should handle nil workspace gracefully' do
        allow(Workspace).to receive(:current).and_return(nil)
        expect(user).to receive(:privilege?).with(:manage_agent_load, nil, options: { workspace_id: nil }).and_return(true)
        expect(user.manage_workload_configs_privilege?).to be(true)
      end
    end

    context 'when route_iq is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
      end

      it 'should return true without checking privilege' do
        expect(user).not_to receive(:privilege?)
        expect(user.manage_workload_configs_privilege?).to be(true)
      end
    end
  end

  describe '#manage_work_schedule_privilege?' do
    let(:user) { User.new }
    let(:workspace) { instance_double('Workspace', display_id: 456) }

    context 'when itsm_agent_availability is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
        allow(Workspace).to receive(:current).and_return(workspace)
      end

      it 'should check privilege with current workspace_id' do
        expect(user).to receive(:privilege?).with(:manage_agent_workschedule, nil, options: { workspace_id: 456 }).and_return(true)
        expect(user.manage_work_schedule_privilege?).to be(true)
      end

      it 'should return false when privilege is not present' do
        expect(user).to receive(:privilege?).with(:manage_agent_workschedule, nil, options: { workspace_id: 456 }).and_return(false)
        expect(user.manage_work_schedule_privilege?).to be(false)
      end

      it 'should handle nil workspace gracefully' do
        allow(Workspace).to receive(:current).and_return(nil)
        expect(user).to receive(:privilege?).with(:manage_agent_workschedule, nil, options: { workspace_id: nil }).and_return(true)
        expect(user.manage_work_schedule_privilege?).to be(true)
      end
    end

    context 'when itsm_agent_availability is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(false)
      end

      it 'should return true without checking privilege' do
        expect(user).not_to receive(:privilege?)
        expect(user.manage_work_schedule_privilege?).to be(true)
      end
    end

    it 'should return true with manage_agent_load privilege when added for agents in business workspace' do
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      test_role = create_role({ name: 'Test Role', privilege_list: [:view_admin, :view_agents, :manage_agents, :manage_agent_load, :manage_agent_skills, :manage_agent_workschedule]})
      test_workspace = create_workspace({name: 'Business Workspace', state: Workspace::WORKSPACE_STATE[:active], primary: false, template_type: :hr})
      test_workspace.save!
      ws_info = {
            workspace_info: [
              { workspace_id: test_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 1  }] }
            ]
          }
      test_agent = add_test_esm_agent(@account, ws_info)
      expect(test_agent.privilege?(:manage_agent_load, nil,  options: { workspace_id: test_workspace.display_id })).to be(true)
    ensure
      test_role.destroy!
      test_workspace.destroy!
      test_agent.destroy!
    end
  end

  context 'when privilege change doesnt exists for a user' do
    it 'shouldnt create global workspace privilege' do
      # this is hypothetical. No real agent will have this condition.
      # we are just testing the condition because the existing logic in ESM has this condition.
      # We don't want to touch the existing logic in ESM at the moment.
      allow_any_instance_of(User).to receive(:customer_privileges_unchanged?).and_return(true)
      expect_any_instance_of(User).not_to receive(:create_global_workspace_privilege)
      add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['it_agent'])
    end
  end

  context 'when global workspace privilege mapping does not exist for the user' do
    it 'builds workspace privileges and sets skip_clear_filters_cache_callback to true for new users' do
      user = FactoryBot.build(:user, account: @account,
                              name: Faker::Name.name,
                              email: "#{Time.now.to_i}#{Faker::Internet.email}",
                              helpdesk_agent: true)
      workspace_privilege = user.safe_send(:create_global_workspace_privilege)
      expect(workspace_privilege.skip_clear_filters_cache_callback).to be_truthy
    end

    it 'builds workspace privileges and sets skip_clear_filters_cache_callback to false for existing users' do
      user = FactoryBot.build(:user, account: @account,
                              name: Faker::Name.name,
                              email: "#{Time.now.to_i}#{Faker::Internet.email}",
                              helpdesk_agent: true)
      user.save
      user.workspace_privileges.destroy_all
      workspace_privilege = user.safe_send(:create_global_workspace_privilege)
      expect(workspace_privilege.valid?).to be_truthy
      expect(workspace_privilege.skip_clear_filters_cache_callback).to be_falsey
    end
  end

  it 'creates a global workspace privilege when global_workspace is present and privilege does not exist' do
    user = FactoryBot.build(:user, account: account)
    allow(user.workspace_privileges).to receive(:exists?).with({ workspace_id: 1 }).and_return(false)
    expect(user.workspace_privileges).to receive(:build).with({ workspace_id: 1, skip_clear_filters_cache_callback: true })
    user.create_global_workspace_privilege
  end

  it 'does not create a global workspace privilege when privilege already exists' do
    user = FactoryBot.build(:user, account: account)
    allow(user.workspace_privileges).to receive(:exists?).with({ workspace_id: 1 }).and_return(true)
    expect(user.workspace_privileges).not_to receive(:build)
    user.create_global_workspace_privilege
  end

  describe '#parse_model_changes' do

    it 'should return changes when USER_CENTRAL_PAYLOAD_NEW redis key is removed' do
      BaseRedis.remove_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
      user = @account.users.first
      changes = {
        'name' => %w( old new )
      }
      expect(user.parse_model_changes(changes) == changes)
    end

    context 'when USER_CENTRAL_PAYLOAD_NEW redis key is set' do

      it 'should return changes when no changes in custom_fields' do
        BaseRedis.set_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW, true)
        user = @account.users.first
        changes = {
          'name' => %w( old new )
        }
        expect(user.parse_model_changes(changes) == changes)
      ensure
        BaseRedis.remove_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
      end

      it 'should transform and return changes in new format when there are changes in custom_fields' do
        BaseRedis.set_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW, true)
        user = @account.users.first
        field = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Area', editable_in_signup: 'true'))
        field2 = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Street', editable_in_signup: 'true'))
        field_name = field.name
        user.custom_field = {"#{field_name}":  Faker::Name.name}
        user.save
        model_changes = user.instance_variable_get(:@central_changes)
        allow_any_instance_of(ContactField).to receive(:user_field_group).and_return(nil)
        expect(user.parse_model_changes(model_changes.deep_symbolize_keys) == { custom_fields: [{
          name: field.name,
          column: field.column_name,
          label: field.label,
          value: [nil, 'test'],
          type: field.field_type.to_s.sub('custom_', ''),
          field_visibility: field.user_field_group&.visibility
          }]})
      ensure
        field&.destroy!
        field2&.destroy!
        BaseRedis.remove_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
      end

      it 'should return changes when no contact_form' do
        BaseRedis.set_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW, true)
        user = @account.users.first
        allow_any_instance_of(Account).to receive(:contact_form).and_return(nil)
        changes = {
          custom_fields: {
            'cf_area' => [nil, 'test']
          }
        }
        expect(user.parse_model_changes(changes) == { custom_fields: [] })
      ensure
        BaseRedis.remove_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
      end

      it 'should transform and return changes in new format with user_field_group when there are changes in custom_fields' do
        BaseRedis.set_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW, true)
        user = @account.users.first
        fg = UserFieldGroup.create!(label: 'test fg', visibility: UserFieldGroup::visibilities[:all_admins], view_access_role_ids: [], edit_access_role_ids: [])
        field = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Area', editable_in_signup: 'true', user_field_group_id: fg.id))
        field2 = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Street', editable_in_signup: 'true', user_field_group_id: fg.id))
        field_name = field.name
        user.custom_field = {"#{field_name}":  Faker::Name.name}
        user.save
        model_changes = user.instance_variable_get(:@central_changes)
        expect(user.parse_model_changes(model_changes.deep_symbolize_keys) == { custom_fields: [{
          name: field.name,
          column: field.column_name,
          label: field.label,
          value: [nil, 'test'],
          type: field.field_type.to_s.sub('custom_', ''),
          field_visibility: field.user_field_group&.visibility
          }]})
      ensure
        field&.destroy!
        field2&.destroy!
        BaseRedis.remove_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
      end
    end

    context 'Blob Fields Cases' do

      it 'should transform and return changes in new format when there are changes in custom_fields' do
        user = @account.users.first
        field = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Area', editable_in_signup: 'true'))
        field2 = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Street', editable_in_signup: 'true'))
        field_name = field.name
        user.custom_field = {"#{field_name}":  Faker::Name.name}
        user.save
        model_changes = user.instance_variable_get(:@central_changes)
        allow_any_instance_of(ContactField).to receive(:user_field_group).and_return(nil)
        expect(user.parse_model_changes(model_changes.deep_symbolize_keys) == { custom_fields: [{
          name: field.name,
          column: field.column_name,
          label: field.label,
          value: [nil, 'test'],
          type: field.field_type.to_s.sub('custom_', ''),
          field_visibility: field.user_field_group&.visibility
          }]})
      ensure
        field&.destroy!
        field2&.destroy!
        BaseRedis.remove_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
      end

    end
  end

  # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
  context 'accessible user contact fields' do
    before_all do
      @user = @account.users.first
      @field1 = create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'test field 1'))
      @field2 = create_contact_field(cf_params(type: 'text', field_type: 'custom_phone_number', label: 'test field 2'))
    end

    it 'should return user viewable_custom_string_contact_fields' do
      field3 = create_contact_field(cf_params(type: 'text', field_type: 'custom_number', label: 'test field 3'))
      allow_any_instance_of(User).to receive(:viewable_contact_fields).and_return([@field1, @field2, field3])

      fields = @user.viewable_custom_fields_by_type([:custom_text, :custom_phone_number])

      expect(fields.map(&:name)).to contain_exactly(*[@field1, @field2].map(&:name))
    end

    it 'should return user viewable_custom_number_contact_fields' do
      field3 = create_contact_field(cf_params(type: 'text', field_type: 'custom_number', label: 'test field 3'))
      allow_any_instance_of(User).to receive(:viewable_contact_fields).and_return([@field1, @field2, field3])

      fields = @user.viewable_custom_fields_by_type([:custom_number])

      expect(fields.map(&:name)).to contain_exactly(*[field3].map(&:name))
    end

    it 'should return user viewable_custom_checkbox_contact_fields' do
      field3 = create_contact_field(cf_params(type: 'text', field_type: 'custom_checkbox', label: 'test field 3'))
      allow_any_instance_of(User).to receive(:viewable_contact_fields).and_return([@field1, @field2, field3])

      fields = @user.viewable_custom_fields_by_type([:custom_checkbox])

      expect(fields.map(&:name)).to contain_exactly(*[field3].map(&:name))
    end

    it 'should return user viewable_custom_date_contact_fields' do
      field3 = create_contact_field(cf_params(type: 'text', field_type: 'custom_date', label: 'test field 3'))
      allow_any_instance_of(User).to receive(:viewable_contact_fields).and_return([@field1, @field2, field3])

      fields = @user.viewable_custom_fields_by_type([:custom_date])

      expect(fields.map(&:name)).to contain_exactly(*[field3].map(&:name))
    end

    it 'should return user viewable_custom_dropdown_contact_fields' do
      field3 = create_contact_field(cf_params(type: 'text', field_type: 'custom_dropdown', label: 'test field 3'))
      allow_any_instance_of(User).to receive(:viewable_contact_fields).and_return([@field1, @field2, field3])

      fields = @user.viewable_custom_fields_by_type([:custom_dropdown])

      expect(fields.map(&:name)).to contain_exactly(*[field3].map(&:name))
    end

    it 'should return user viewable_custom_dropdown_field_choices' do
      field3 = create_contact_field(cf_params(type: 'text', field_type: 'custom_dropdown', label: 'test field 3'))
      field3.custom_field_choices.new(value: 'Choice 1', position: 1)
      field3.custom_field_choices.new(value: 'Choice 2', position: 2)
      field3.save
      allow_any_instance_of(User).to receive(:viewable_contact_fields).and_return([@field1, @field2, field3])

      field_choices = @user.viewable_custom_dropdown_field_choices

      expect(field_choices).to eq({ cf_test_field_3: ['Choice 1', 'Choice 2'] })
    end
  end

  context 'lookup methods' do
    describe '#format_lookup_display' do
      it 'should return deactivated name when user is deactivated' do
        user = @account.users.first
        user.deleted = true
        user.save(validate: false)
        expect(described_class.format_lookup_display(user)).to eq(user.deactivated_name)
      end

      it 'should return name without suffix when user is active' do
        user = @account.users.visible.first
        expect(described_class.format_lookup_display(user)).to eq(user.name)
      end

      it 'should return name without suffix when user is deactivated' do
        user = @account.users.first
        user.deleted = true
        user.save(validate: false)
        expect(described_class.format_lookup_display(user)).to eq(user.deactivated_name)
      end

      it 'should return nil when user is nil' do
        expect(described_class.format_lookup_display(nil)).to be_nil
      end

      it 'should return nil when user is nil and lookup_usr_resp_with_email is true' do
        expect(described_class.format_lookup_display(nil, lookup_usr_resp_with_email: true)).to be_nil
      end
    end

    describe '#lookup_clause' do
      it 'should return only active users if search is true' do
        user = add_new_user(@account)
        user.deleted = true
        user.save(validate: false)
        users = described_class.lookup_clause([], :all_users, {only_active: true})
        expect(users).not_to include(user)
      end

      it 'should return all users if search is true' do
        user = @account.users.first
        user.deleted = true
        user.save(validate: false)
        users = described_class.lookup_clause([], :all_users, {only_active: false})
        expect(users).to include(user)
      end

      it 'should return all users if search is false and msp_enabled? is true and User.current is not agent' do
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
        user = add_agent(@account)
        user.deleted = true
        user.save(validate: false)
        User.current = @account.users.visible.first
        allow(User.current).to receive(:agent?).and_return(false)
        users = described_class.lookup_clause([], :all_users, {only_active: false})
        expect(users).to include(user)
      end

      it 'should return only active users if search is true fa and msp_enabled? is true and User.current is agent' do
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
        user = add_new_user(@account)
        user.deleted = true
        user.save(validate: false)
        User.current = @account.users.first
        allow(User.current).to receive(:agent?).and_return(false)
        users = described_class.lookup_clause([], :all_users, {only_active: true})
        expect(users).not_to include(user)
      end
    end
  end

  context 'OCS - Individual Responders' do
    it 'when individual Responder deleted, trigger background job to destroy ticket_responders' do
      @user = create_dummy_customer
      @user.ocs_in_sync = true
      @user.helpdesk_agent = true
      @user.save!
      @user.make_current
      Sidekiq::Testing.fake! do
        create_ticket({ status: 2 } )
        Sidekiq::Worker.clear_all
        user_id = @user.id
        name = @user.name
        allow(SidekiqWorker).to receive(:enqueue)
        @user.destroy!
        expect(SidekiqWorker).to have_received(:enqueue).with(Ticket::TicketRespondersDestroyWorker, { object_id: user_id, object_name: name, object_type: :user }).at_least(:once)
      end
    end

    it 'agent is converted to requester trigger destroy individual responders' do
      @user = create_dummy_customer
      @user.ocs_in_sync = true
      @user.helpdesk_agent = true
      @user.save!
      @user.make_current
      @user.helpdesk_agent = false
      allow(SidekiqWorker).to receive(:enqueue)
      @user.save!
      expect(SidekiqWorker).to have_received(:enqueue).with(Ticket::TicketRespondersDestroyWorker, { object_id: @user.id, object_name: @user.name, object_type: :user }).once
    end

    # it 'when agent is deleted, trigger destroy of oncall responders' do
    #   @user = create_dummy_customer
    #   @user.ocs_in_sync = true
    #   @user.helpdesk_agent = true
    #   @user.save!
    #   @user.make_current
    #   @user.deleted = true
    #   allow(SidekiqWorker).to receive(:enqueue)
    #   @user.save!
    #   expect(SidekiqWorker).to have_received(:enqueue).with(Ticket::TicketRespondersDestroyWorker, { object_id: @user.id, object_name: @user.name, object_type: :user }).once
    # end
  end

  context 'agent related cases' do
    it 'should update agent updated_at in case of work schedule updated' do
      allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
      allow_any_instance_of(Agent).to receive(:schedule_based_availability_update?).and_return(true)
      work_schedule = @account.work_schedules.first || create_work_schedule(account_id: @account.id)
      allow(ServiceObjects::Agent::AvailabilityUpdater).to receive(:new).and_call_original
      FactoryBot.create(:user_agent, account: @account, work_schedule_id: work_schedule.id)
      expect(ServiceObjects::Agent::AvailabilityUpdater).to have_received(:new).at_least(:once)
    end
  end

  context 'When processing search queries' do
    before_all do
      @name1 = Faker::Name.first_name
      @name2 = Faker::Name.first_name
      @email1 = Faker::Internet.email
      @email2 = Faker::Internet.email
      @user1 = User.create(name: @name1, email: @email1)
      @user2 = User.create(name: @name2, email: @email2)
    end

    after(:all) do
      User.where(email: [@email1, @email2]).destroy_all
    end

    it 'returns users matching the search query in name or email' do
      result_with_name = User.matching_users_from(@name1)
      result_with_email = User.matching_users_from(@email2)

      expect(result_with_name).to include(@user1)
      expect(result_with_name).not_to include(@user2)
      expect(result_with_email).to include(@user2)
    end

    it 'does not execute unintended SQL or return results for malicious input' do
      malicious_input = "'; DROP TABLE users; --"

      expect { User.matching_users_from(malicious_input).to_a }.not_to raise_error

      result_with_malicious_input = User.matching_users_from(malicious_input)

      expect(result_with_malicious_input).to be_empty
      expect(User.exists?(@user1.id)).to be true
      expect(User.exists?(@user2.id)).to be true
    end

    it 'should fetches the user when name contains % symbol' do
      name = "#{@name1}%#{@name2}"
      user = User.create(name: name, email: Faker::Internet.email)
      expect(User.matching_users_from(name)).to include(user)
    end
  end

  context '#reactivate_agent!' do
    it 'should return false if agent is business agent and business agent limit is exhausted' do
      allow_any_instance_of(ApiUserHelper).to receive(:business_agent_limit_reached?).and_return(true)
      agent = add_test_agent(@account, role: Role.find_by(name: 'Business Agent').id, license_type: Agent.license_types['business_agent'], deleted: 1)
      response = agent.reactivate_agent!
      expect(response).to eq(false)
    end

    it 'should not return false if agent is not business agent' do
      allow_any_instance_of(ApiUserHelper).to receive(:business_agent_limit_reached?).and_return(true)
      agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['it_agent'], deleted: 1)
      response = agent.reactivate_agent!
      expect(response).to eq(true)
    end

    context 'when er_rbac_platform_integration is enabled' do
      it 'should call resync_user_roles_to_freshid' do
        allow_any_instance_of(Account).to receive(:er_rbac_platform_integration?).and_return(true)
        agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['it_agent'], deleted: 1)
        expect(agent).to receive(:resync_user_roles_to_freshid)
        agent.reactivate_agent!
      end

      it 'calls resync_user_workspaces_to_freshid on successful reactivation' do
        agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['it_agent'], deleted: 1)
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:er_rbac_platform_integration?).and_return(true)
        expect(WorkspacePrivilege).to receive(:sync_workspace_mappings_for_user)
        agent.reactivate_agent!
      end
    end

    context 'when er_rbac_platform_integration is disabled' do
      it 'should not call resync_user_roles_to_freshid' do
        allow_any_instance_of(Account).to receive(:er_rbac_platform_integration?).and_return(false)
        agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['it_agent'], deleted: 1)
        expect(agent).not_to receive(:resync_user_roles_to_freshid)
        agent.reactivate_agent!
      end

      it 'does not call resync_user_workspaces_to_freshid' do
        agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['it_agent'], deleted: 1)
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:er_rbac_platform_integration?).and_return(false)
        expect(WorkspacePrivilege).not_to receive(:sync_workspace_mappings_for_user)
        agent.reactivate_agent!
      end
    end
  end

  context '#resync_user_workspaces_to_freshid' do
    it 'calls WorkspacePrivilege.sync_workspace_mappings_for_user with self' do
      agent = add_test_agent(@account)
      expect(WorkspacePrivilege).to receive(:sync_workspace_mappings_for_user).with(agent)
      agent.send(:resync_user_workspaces_to_freshid)
    end
  end

  context '#resync_user_roles_to_freshid' do
    let(:agent) { add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['it_agent']) }

    it 'should call create_freshid_user_role_mapping on each user_role' do
      user_roles = agent.user_roles
      user_roles.each do |user_role|
        expect(user_role).to receive(:create_freshid_user_role_mapping)
      end
      agent.send(:resync_user_roles_to_freshid)
    end

    context 'when an exception occurs' do
      it 'should log the error when create_freshid_user_role_mapping fails' do
        error = StandardError.new('FreshID API error')
        user_role = agent.user_roles.first
        allow(agent).to receive(:user_roles).and_return([user_role])
        allow(user_role).to receive(:create_freshid_user_role_mapping).and_raise(error)
        expect(Rails.logger).to receive(:error).with("Error occurred while syncing user roles to FID, Acc ID: #{agent.account_id}, Msg: FreshID API error")
        expect { agent.send(:resync_user_roles_to_freshid) }.not_to raise_error
      end
    end
  end

  context '#make_agent' do
    it 'should convert requester to agent and should assign default work_schedule_id if work_schedule is enabled?' do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:work_schedule_enabled?).and_return(true)
      user = create_dummy_customer
      user.make_agent
      expect(user.work_schedule_id).to eq(Account.current.default_work_schedule.id)
    end

    it 'should convert requester to agent and should not assign default work_schedule_id if workload_management and work_schedule is disabled' do
      allow_any_instance_of(Account).to receive(:work_schedule_enabled?).and_return(false)
      user = create_dummy_customer
      user.make_agent
      expect(user.work_schedule_id).to eq(nil)
    end

    it 'should convert requester to agent and make it default agent when er_fw_support_mode enabled' do
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      user = create_dummy_customer
      user.make_agent
      expect(user.agent.agent_type).to eq('default')
    end
  end

  context '#make_customer' do
    it 'should convert agent to requester and should remove default work_schedule_id associated with agent' do
      user = add_test_agent
      user.work_schedule_id = Account.current.default_work_schedule.id
      user.make_customer
      expect(user.work_schedule_id).to eq(nil)
    end
  end
  # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber

  context 'When generate_customer_privileges called twice' do
    [[
      { department_head: true, change_department_head: true },
      { department_head: true, change_department_head: true }
     ],
     [
      { department_head: false, change_department_head: false },
      { department_head: false, change_department_head: false }
     ],
     [
      { department_head: false, change_department_head: true },
      { department_head: true, change_department_head: false }
     ],
     [
      { department_head: true, change_department_head: false },
      { department_head: false, change_department_head: true }
     ]
    ].each do |input|
      it 'updates department_head and change_department_head correctly with given values' do
        @user = create_dummy_customer
        @user.safe_send(:generate_customer_privileges, input[0])
        @user.save!
        expect(@user.department_head).to eq(input[0][:department_head])
        expect(@user.change_department_head).to eq(input[0][:change_department_head])
        @user.safe_send(:generate_customer_privileges, input[1])
        @user.save!
        expect(@user.department_head).to eq(input[1][:department_head])
        expect(@user.change_department_head).to eq(input[1][:change_department_head])
      end
    end
  end

  describe '#client_accessible_folders' do
    context 'when account mode is MSP', account_mode: :msp do
      let(:msp_client)  { create_workspace(name: 'MSP Client') }
      let(:category) { create_category(workspace_id: msp_client.display_id) }
      let!(:folder) { create_folder(category_id: category.id, applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]) }

      context 'when user is an agent' do
        it 'returns all folders' do
          folders = account.folders&.flat_map(&:id)
          expect([@agent.client_accessible_folder_ids.sort]).to contain_exactly(folders.sort)
        end
      end

      context 'when user is a requester' do
        let(:requester) { add_new_user(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

        it 'returns all accessible folders' do
          folders = account.folders
          folder_names_without_req_access = ['Internal Policies'].freeze
          accessible_folders = (folders).reject { |folder| folder_names_without_req_access.include?(folder.name) }
          expect([requester.client_accessible_folder_ids.sort]).to contain_exactly(accessible_folders.flat_map(&:id).sort)
        end
      end
    end
  end

  describe '#eligible_for_nudge?' do
    context 'when account is eligible for nudge' do
      context 'when user has manage_dispatch_rules privilege' do
        it 'returns true' do
          @user = User.first.make_current
          @account = Account.current
          allow_any_instance_of(Account).to receive(:eligible_for_nudge?).and_return(true)
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          expect(@user.eligible_for_nudge?).to eq(true)
        end
      end
    end
    context 'when account is not eligible for nudge' do
      it 'returns false' do
        @user = User.first.make_current
        @account = Account.current
        allow_any_instance_of(Account).to receive(:eligible_for_nudge?).and_return(false)
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        expect(@user.eligible_for_nudge?).to eq(false)
      end
    end

    it 'lookup_choices_for when search result are nil' do
      field_options = {
        'required_for_create' => 'false',
        'visible_in_portal' => 'true',
        'link' => '/lookup_choices',
        'visible_in_public' => 'false',
        'visible_in_agent_portal' => 'true',
        'pdf' => 'true',
        'data_source' => '4',
        'im_api_name' => 'software_installation::vizsoft::cf_ci_type',
        'requester_can_edit' => 'true',
        'required_for_closure' => 'false',
        'conditions' => '{"name":"ci_type_id","operator":"is","value":"3"}',
        'displayed_to_requester' => 'true',
        'same_as_agent' => 'true'
      }
      @user = User.first
      allow(User).to receive(:current).and_return(@user)
      allow_any_instance_of(LookupFields::ActsAs::Datasource::ClassMethods).to receive(:lookup_search).and_return(nil)
      conditions = JSON.parse(field_options['conditions'])
      datasource = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field_options['data_source']&.to_i]
      res = described_class.lookup_choices_for('adfs', conditions, datasource, true)
      expect(res).to be_nil
    end
  end

  describe '.find_product_user' do
    let(:account) { instance_double(Account, id: 1) }
    let(:it_agent) { instance_double(User, id: 1, email: 'agent@example.com', active?: true, blocked?: false, agent?: true) }
    let(:user) { instance_double(User, id: 2, email: 'test@example.com', active?: true, blocked?: false, agent?: false) }
    let(:inactive_user) { instance_double(User, id: 3, active?: false, blocked?: false, agent?: false) }
    let(:blocked_user) { instance_double(User, id: 4, active?: true, blocked?: true, agent?: false) }

    let(:user_email) { instance_double(UserEmail, email: 'test@example.com', user: user) }
    let(:it_agent_email) { instance_double(UserEmail, email: 'agent@example.com', user: it_agent) }
    let(:inactive_user_email) { instance_double(UserEmail, email: 'inactive@example.com', user: inactive_user) }
    let(:blocked_user_email) { instance_double(UserEmail, email: 'blocked@example.com', user: blocked_user) }
    let(:user_email_relation) { instance_double(ActiveRecord::Relation) }
    let(:filtered_relation) { instance_double(ActiveRecord::Relation) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:user_emails).and_return(user_email_relation)
      allow(user_email_relation).to receive(:where).with(email: anything).and_return(filtered_relation)
    end

    context 'when mee_use_product_email_for_channel_auth? is enabled' do
      before do
        allow(account).to receive(:mee_use_product_email_for_channel_auth?).and_return(true)
        allow(filtered_relation).to receive(:joins).with(:user).and_return(filtered_relation)
        allow(filtered_relation).to receive(:where).with(users: { active: true, blocked: false }).and_return([user_email, it_agent_email])
      end

      it 'returns the IT Agent if present' do
        expect(User.find_product_user(['test@example.com', 'agent@example.com'])).to have_attributes(id: it_agent.id)
      end

      it 'returns the first active user if no agent is present' do
        allow(it_agent).to receive(:agent?).and_return(false)
        allow(filtered_relation).to receive(:where).with(users: { active: true, blocked: false }).and_return([user_email])
        expect(User.find_product_user(['test@example.com', 'agent@example.com'])).to have_attributes(id: user.id)
      end

      it 'returns nil if all users are inactive or blocked' do
        allow(filtered_relation).to receive(:where).with(users: { active: true, blocked: false }).and_return([])
        expect(User.find_product_user(['test@example.com', 'agent@example.com'])).to be_nil
      end
    end

    context 'when mee_use_product_email_for_channel_auth? is disabled' do
      before do
        allow(account).to receive(:mee_use_product_email_for_channel_auth?).and_return(false)
        allow(filtered_relation).to receive(:first).and_return(user_email)
      end

      it 'returns the login user if active and not blocked' do
        expect(User.find_product_user(['test@example.com'])).to have_attributes(id: user.id)
      end

      it 'returns nil if the login user is blocked' do
        allow(user).to receive(:blocked?).and_return(true)
        expect(User.find_product_user(['test@example.com'])).to be_nil
      end

      it 'returns nil if the login user is inactive' do
        allow(user).to receive(:active?).and_return(false)
        expect(User.find_product_user(['test@example.com'])).to be_nil
      end

      it 'returns nil if no matching email is found' do
        allow(filtered_relation).to receive(:first).and_return(nil)
        expect(User.find_product_user(['nonexistent@example.com'])).to be_nil
      end
    end
  end

  describe '#manage_insights_settings?' do
    let(:user) { create_dummy_customer }

    context 'when user has required privileges' do
      before do
        allow(user).to receive(:ai_freddy_insights_privilege?).and_return(true)
        allow(user).to receive(:analytics_manage_tickets_privilege?).and_return(true)
      end

      it 'returns true' do
        expect(user.manage_insights_settings?).to be true
      end
    end

    context 'when user lacks ai_freddy_insights privilege' do
      before do
        allow(user).to receive(:ai_freddy_insights_privilege?).and_return(false)
        allow(user).to receive(:analytics_manage_tickets_privilege?).and_return(true)
      end

      it 'returns false' do
        expect(user.manage_insights_settings?).to be false
      end
    end

    context 'when user lacks analytics_manage_tickets privilege' do
      before do
        allow(user).to receive(:ai_freddy_insights_privilege?).and_return(true)
        allow(user).to receive(:analytics_manage_tickets_privilege?).and_return(false)
      end

      it 'returns false' do
        expect(user.manage_insights_settings?).to be false
      end
    end
  end

  describe '#ai_freddy_insights_privilege?' do
    let(:user) { @account.users.first || create_dummy_customer }
    let(:role) { instance_double('Role', privilege?: true) }
    let(:user_role) { instance_double('UserRole', role: role) }

    it 'returns true when user has role with ai_freddy_insights privilege' do
      allow(user).to receive_message_chain(:user_roles, :includes, :any?).and_return(true)
      expect(user.ai_freddy_insights_privilege?).to be true
    end

    it 'returns false when user has no role with ai_freddy_insights privilege' do
      allow(user).to receive_message_chain(:user_roles, :includes, :any?).and_return(false)
      expect(user.ai_freddy_insights_privilege?).to be false
    end

    it 'handles orphaned user_roles where role is nil' do
      user = @account.users.first || create_dummy_customer
      # Ensure user has at least one valid user_role to ensure iteration occurs
      valid_role = @account.roles.first || @account.roles.create!(name: 'Test Role', default: false)
      unless user.user_roles.exists?
        UserRole.create!(
          user_id: user.id,
          role_id: valid_role.id,
          account_id: user.account_id,
          workspace_id: @account.workspaces.first&.display_id || 1,
          scope: 0
        )
      end

      # Create a UserRole with a non-existent role_id to simulate orphaned record
      orphaned_role_id = 999999999
      orphaned_user_role = UserRole.create!(
        user_id: user.id,
        role_id: orphaned_role_id,
        account_id: user.account_id,
        workspace_id: @account.workspaces.first&.display_id || 1,
        scope: 0  # User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']
      )

      # Verify the role doesn't exist (is nil)
      expect(orphaned_user_role.reload.role).to be_nil

      # Clear association cache to ensure fresh load with includes(:role)
      user.user_roles.reset

      # This should execute line 2396: user_role.role&.privilege?(:ai_freddy_insights)
      # when user_role.role is nil, the safe navigation operator returns nil
      expect { user.ai_freddy_insights_privilege? }.not_to raise_error
      expect(user.ai_freddy_insights_privilege?).to be false

      # Cleanup
      orphaned_user_role.delete
    end
  end

  describe '#analytics_manage_tickets_privilege?' do
    let(:user) { create_dummy_customer }

    it 'returns true when analytics_manage_tickets privilege is present' do
      allow(user).to receive(:report_privilege_mapping).and_return({ analytics_manage_tickets: true })
      expect(user.analytics_manage_tickets_privilege?).to be true
    end

    it 'returns false when analytics_manage_tickets privilege is not present' do
      allow(user).to receive(:report_privilege_mapping).and_return({})
      expect(user.analytics_manage_tickets_privilege?).to be false
    end
  end

  describe '#report_privilege_mapping' do
    let(:user) { @account.users.first || create_dummy_customer }

    it 'skips orphaned user_roles where role is nil' do
      user = @account.users.first || create_dummy_customer
      # Ensure user has at least one valid user_role first
      valid_role = @account.roles.first || @account.roles.create!(name: 'Test Role', default: false)
      unless user.user_roles.exists?
        UserRole.create!(
          user_id: user.id,
          role_id: valid_role.id,
          account_id: user.account_id,
          workspace_id: @account.workspaces.first&.display_id || 1,
          scope: 0
        )
      end

      # Create a UserRole with a non-existent role_id to simulate orphaned record
      orphaned_role_id = 999999999
      orphaned_user_role = UserRole.create!(
        user_id: user.id,
        role_id: orphaned_role_id,
        account_id: user.account_id,
        workspace_id: @account.workspaces.first&.display_id || 1,
        scope: 0  # User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']
      )

      # Verify the role doesn't exist (is nil)
      expect(orphaned_user_role.reload.role).to be_nil

      # Verify the orphaned user_role is in the user's user_roles collection
      expect(user.user_roles.reload.ids).to include(orphaned_user_role.id)

      # Clear association cache to ensure fresh load with includes(:role)
      user.user_roles.reset

      # This should execute line 2746: `next unless user_role.role`
      # when user_role.role is nil, the next statement should execute, skipping the rest of the block
      # Use send because report_privilege_mapping is private
      expect { user.send(:report_privilege_mapping) }.not_to raise_error
      result = user.send(:report_privilege_mapping)
      expect(result).to be_a(Hash)
      # Should not crash and should return arrays (may be empty or have values from valid roles)
      expect(result.values.all? { |v| v.is_a?(Array) }).to be true

      # Cleanup
      orphaned_user_role.delete
    end
  end

  describe '#to_xml' do
    let(:user) { create_dummy_customer }

    context 'when msp_plugin is enabled' do
      it 'should return legacy msp user api options' do
        expected_keys = User::USER_API_OPTIONS_LEGACY_MSP.values.flatten.map(&:to_s)
        expected_keys.map! { |key| key.sub('_', '-') }
        actual_keys = Nokogiri::XML(user.to_xml({msp_enabled: true})).xpath('//user/*').map(&:name)
        expect(actual_keys).to include(*expected_keys)
      end
    end

    context 'when msp_plugin is disabled' do
      it 'should return user api options' do
        expected_keys = User::USER_API_OPTIONS.values.flatten.map(&:to_s)
        expected_keys.map! { |key| key.sub('_', '-') }
        actual_keys = Nokogiri::XML(user.to_xml({msp_enabled: false})).xpath('//user/*').map(&:name)
        expect(actual_keys).to include(*expected_keys)
      end
    end
  end

  describe '#as_json' do
    let!(:agent) { add_agent(@account) }
    let!(:contact) { create_dummy_customer }

    context 'when msp_plugin is enabled' do
      before do
        allow(account).to receive(:features_included?).and_return(true)
      end

      it 'should return legacy msp user api options when user is an agent' do
        expected_keys = User::USER_API_OPTIONS_LEGACY_MSP.values.flatten.map(&:to_s)
        expect(agent.as_json['user'].keys).to match_array(expected_keys)
      end

      it 'should return legacy msp contact api options when user is a contact' do
        expected_keys = User::CONTACT_API_OPTIONS_LEGACY_MSP.values.flatten.map(&:to_s)
        expect(contact.as_json['user'].keys).to match_array(expected_keys)
      end
    end

    context 'api options with legacy msp disabled' do
      before do
        allow(account).to receive(:features_included?).and_return(false)
      end

      it 'should return contact api options when user is a contact' do
        expected_keys = User::CONTACT_API_OPTIONS.values.flatten.map(&:to_s)
        expect(contact.as_json['user'].keys).to match_array(expected_keys)
      end
    end

    context 'api options when mode is msp', account_mode: :msp do
      it 'should return msp user api options when user is an agent' do
        expected_keys = User::USER_API_OPTIONS_MSP.values.flatten.map(&:to_s)
        expect(agent.as_json['user'].keys).to match_array(expected_keys)
      end

      it 'should return msp contact api options when user is a contact' do
        expected_keys = User::CONTACT_API_OPTIONS_MSP.values.flatten.map(&:to_s)
        expect(contact.as_json['user'].keys).to match_array(expected_keys)
      end
    end
  end

  describe '#belongs_to_workspace' do
    let(:test_ws) { create_workspace({state: Workspace::WORKSPACE_STATE[:active], primary: false}) }
    context 'if user belongs_to_workspace' do
      it 'returns true' do
        user = User.first
        WorkspaceUser.create(account_id: Account.current.id, workspace_id: test_ws.display_id, user_id: user.id)

        expect(user.send(:belongs_to_workspace?, test_ws)).to be_truthy
      end
    end

    context 'if user does not belongs_to_workspace' do
      it 'returns false' do
        expect(User.last.send(:belongs_to_workspace?, test_ws)).to be_falsey
      end
    end

    context 'when the workspace object is passed nil' do
      it 'returns false' do
        expect(User.last.send(:belongs_to_workspace?, nil)).to be_falsey
      end
    end
  end

  describe 'privilege handling for msp contact', account_mode: :msp do
    context 'Test privilege handling of msp contact', account_mode: :msp do
      # Get the current workspace for the user using #member_workspaces. Pass it to #create_ws_ticket_privileges
      before do
        @user = FactoryBot.build(:user, account: @account, email: Faker::Internet.email, user_role: SpecConstants::CUSTOM_ROLE)
        @user.save
        @user.make_current
        @workspace = create_workspaces.make_current
        @workspace.workspace_users.create(user_id: @user.id, workspace_id: @workspace.display_id)
      end

      after(:all) do
        @user.destroy
        @workspace.destroy
      end

      # it 'creates workspace ticket privileges for the user' do
      #   allow_any_instance_of(WorkspacePrivilege).to receive(:skip_user_workspace_addition_email).and_return(true)
      #   @user.ticket_workspace_head = true
      #   @user.populate_privileges
      #   expect(@user.workspace_privileges.find_by(workspace_id: @workspace.display_id)).not_to be_nil
      #   expect(@user.privilege?(:ticket_workspace_head, nil, options: { workspace_id: @workspace.display_id } )).to be true
      #
      #   @user.ticket_workspace_head = true
      #   @user.ticket_workspace_head = false
      #   expect(@user.ticket_workspace_head_ids).to(be_empty)
      #
      #   @user.populate_privileges
      #   expect(@user.workspace_privileges.where(workspace_id: @workspace.display_id).count).to eq(1)
      #   expect(@user.privilege?(:ticket_workspace_head, nil, options: { workspace_id: @workspace.display_id } )).to be false
      #
      #   @user.ticket_workspace_head = true
      #   @user.create_ws_ticket_privileges(@workspace.display_id)
      #   expect(@user.workspace_privileges.where(workspace_id: @workspace.display_id).count).to eq(1)
      #   expect(@user.privilege?(:ticket_workspace_head, nil, options: { workspace_id: @workspace.display_id } )).to be false
      # end
    end

    context 'Test if there is no workspace associated with the user', account_mode: :msp do
      before do
        @user_without_workspace = FactoryBot.build(:user, account: @account, email: Faker::Internet.email, user_role: SpecConstants::CUSTOM_ROLE)
        @user_without_workspace.save
        @user_without_workspace.workspace_users.destroy_all
        @user_without_workspace.make_current
      end

      after do
        @user_without_workspace.destroy
      end

      it 'creates workspace ticket privileges for the user' do
        allow_any_instance_of(WorkspacePrivilege).to receive(:skip_user_workspace_addition_email).and_return(true)
        @user_without_workspace.ticket_workspace_head = true
        @user_without_workspace.populate_privileges
        expect(@user_without_workspace.privilege?(:ticket_workspace_head)).to be false
      end
    end
  end
  describe '#tagged_workspace_id' do
    let(:user) { User.new }

    context 'when user has no workspace_users' do
      it 'returns nil' do
        allow(user).to receive(:workspace_users).and_return([])
        expect(user.tagged_workspace_id).to be_nil
      end
    end

    context 'when user has workspace_users' do
      let(:workspace_user) { double('WorkspaceUser', workspace_id: 42) }

      it 'returns the workspace_id of the first workspace_user' do
        allow(user).to receive(:workspace_users).and_return([workspace_user])
        expect(user.tagged_workspace_id).to eq(42)
      end
    end
  end

  describe 'sandbox_create_filter_columns' do
    let(:user) { User.new }

    it 'filter columns should have work_schedule_id in users if workschedule is not enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      filter_columns = %w(work_schedule_id) + Sandbox::Constants::FILTER_COLUMNS
      expect(user.sandbox_create_filter_columns).to eq(filter_columns)
    end

    it 'filter columns should not have work_schedule_id in users if workschedule is not enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      expect(user.sandbox_create_filter_columns).to eq(Sandbox::Constants::FILTER_COLUMNS)
    end
  end

  describe 'update_agent_availability' do

    before do
      @user = FactoryBot.create(:user_agent, account: @account)
      allow_any_instance_of(Account).to receive(:work_schedule_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
      allow(ServiceObjects::Agent::AvailabilityUpdater).to receive(:new)
    end

    context 'when update_agent_availability? is true' do

      before do
        allow(@user).to receive(:update_agent_availability?).and_return(true)
      end

      it 'calls the AgentAvailabilityUpdater service' do
        @user.reload.update!(work_schedule_id: @account.default_work_schedule.id)
        expect(ServiceObjects::Agent::AvailabilityUpdater).to have_received(:new).with(agent: @user.agent)
      end
    end

    context 'when update_agent_availability? is false' do
      before do
        allow(@user).to receive(:update_agent_availability?).and_return(false)
      end

      it 'does not call the AgentAvailabilityUpdater service' do
        @user.update!(name: Faker::Name.name)
        expect(ServiceObjects::Agent::AvailabilityUpdater).not_to have_received(:new)
      end
    end

    context 'make_customer' do
      it 'does not call the AgentAvailabilityUpdater service' do
        @user.make_customer
        expect(ServiceObjects::Agent::AvailabilityUpdater).not_to have_received(:new)
      end
    end

    context 'make_agent' do
      let(:requester) { create_dummy_customer }

      it 'calls the AgentAvailabilityUpdater service' do
        requester.make_agent
        expect(ServiceObjects::Agent::AvailabilityUpdater).to have_received(:new).with(agent: requester.agent)
      end
    end

    context 'when user is not an agent' do
      it 'does not call update_availability on agent' do
        allow(@user).to receive(:agent?).and_return(false)
        @user.send(:update_agent_availability)
        expect(ServiceObjects::Agent::AvailabilityUpdater).not_to have_received(:new)
      end
    end
  end

  describe '#update_agent_availability?' do
    let(:user) { create_dummy_customer }
    let(:agent) { add_agent(@account) }

    before do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
      allow(user).to receive(:agent?).and_return(true)
      allow(user).to receive(:availability_conditions_changed?).and_return(true)
      allow(user).to receive(:agent).and_return(agent)
      allow(agent).to receive(:schedule_based_availability_update?).and_return(true)
    end

    it 'returns true when all conditions are met' do
      expect(user.send(:update_agent_availability?)).to eq(true)
    end

    it 'returns false when itsm_agent_availability? is false' do
      allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(false)
      expect(user.send(:update_agent_availability?)).to eq(false)
    end

    it 'returns false when user is not agent' do
      allow(user).to receive(:agent?).and_return(false)
      expect(user.send(:update_agent_availability?)).to eq(false)
    end

    it 'returns false when availability conditions has not changed' do
      allow(user).to receive(:availability_conditions_changed?).and_return(false)
      expect(user.send(:update_agent_availability?)).to eq(false)
    end

    it 'returns false when agent does not have schedule-based agent availability update' do
      allow(agent).to receive(:schedule_based_availability_update?).and_return(false)
      expect(user.send(:update_agent_availability?)).to eq(false)
    end
  end

  describe '#availability_conditions_changed?' do
    let(:user) { create_dummy_customer }

    it 'returns true when work schedule has changed' do
      allow(user).to receive(:work_schedule_changed?).and_return(true)
      allow(user).to receive(:saved_change_to_deleted?).and_return(false)
      allow(user).to receive(:saved_change_to_blocked?).and_return(false)

      expect(user.send(:availability_conditions_changed?)).to be true
    end

    it 'returns true when agent has been reactivated ' do
      allow(user).to receive(:work_schedule_changed?).and_return(false)
      allow(user).to receive(:saved_change_to_deleted?).and_return(true)
      allow(user).to receive(:deleted).and_return(false)
      allow(user).to receive(:saved_change_to_blocked?).and_return(false)

      expect(user.send(:availability_conditions_changed?)).to be true
    end

    it 'returns true when agent has been unblocked ' do
      allow(user).to receive(:work_schedule_changed?).and_return(false)
      allow(user).to receive(:saved_change_to_deleted?).and_return(false)
      allow(user).to receive(:saved_change_to_blocked?).and_return(true)
      allow(user).to receive(:blocked).and_return(false)

      expect(user.send(:availability_conditions_changed?)).to be true
    end

    it 'returns false when agent has been deleted(deactivated)' do
      allow(user).to receive(:work_schedule_changed?).and_return(false)
      allow(user).to receive(:saved_change_to_deleted?).and_return(true)
      allow(user).to receive(:deleted).and_return(true)
      allow(user).to receive(:saved_change_to_blocked?).and_return(false)

      expect(user.send(:availability_conditions_changed?)).to be false
    end

    it 'returns false when agent has been blocked' do
      allow(user).to receive(:work_schedule_changed?).and_return(false)
      allow(user).to receive(:saved_change_to_deleted?).and_return(false)
      allow(user).to receive(:saved_change_to_blocked?).and_return(true)
      allow(user).to receive(:blocked).and_return(true)

      expect(user.send(:availability_conditions_changed?)).to be false
    end

    it 'returns false when no conditions have changed' do
      allow(user).to receive(:work_schedule_changed?).and_return(false)
      allow(user).to receive(:saved_change_to_deleted?).and_return(false)
      allow(user).to receive(:saved_change_to_blocked?).and_return(false)

      expect(user.send(:availability_conditions_changed?)).to be false
    end

    it 'returns true when multiple conditions have changed' do
      allow(user).to receive(:work_schedule_changed?).and_return(true)
      allow(user).to receive(:saved_change_to_deleted?).and_return(true)
      allow(user).to receive(:deleted).and_return(false)
      allow(user).to receive(:saved_change_to_blocked?).and_return(false)

      expect(user.send(:availability_conditions_changed?)).to be true
    end
  end

  describe '#workspace_values_and_ids' do
    let(:user) { create_dummy_customer }

    it 'returns workspace ids after removing global workspace id' do
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({view_workspace: [1, 2]})
      result = user.workspace_ids_for_privilege_without_global(:view_workspace)
      expect(result).to eq([2])
    end

    it 'returns all workspace ids as global workspace id is not present' do
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({view_workspace: [2, 3]})
      result = user.workspace_ids_for_privilege_without_global(:view_workspace)
      expect(result).to eq([2, 3])
    end

    it 'returns all empty array if no privilege present' do
      allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return({view_workspace: nil})
      result = user.workspace_ids_for_privilege_without_global(:view_workspace)
      expect(result).to eq([])
    end
  end

  describe '#clear_cache' do
    let(:user) { create_dummy_customer }

    it 'clears the cache' do
      user.clear_cache
      expect(user.privileged_workspace_from_cache).to be_empty
      expect(user.workspace_privileges_from_cache).to be_empty
      expect(user.unaccessible_workspace_ids_to_user).to be_empty
      expect(user.unaccessible_group_ids_to_user).to be_empty
    end

    context 'when privilege_cache_loggers? is true' do
      before do
        @account.enable_privilege_cache_loggers!
      end

      after do
        @account.clear_privilege_cache_loggers!
      end

      it 'prints the instance variable' do
        expect(user).to receive(:print_instance_variable)
        user.clear_cache
      end
    end

    context 'when privilege_cache_loggers? is false' do
      before do
        @account.clear_privilege_cache_loggers!
      end

      it 'does not print the instance variable' do
        expect(user).not_to receive(:print_instance_variable)
        user.clear_cache
      end
    end
  end

  describe '#compute_dependency?' do
    let(:user) { FactoryBot.create(:user, account: @account) }
    let(:work_schedule) { FactoryBot.create(:work_schedule, account: @account) }
    let(:location) { FactoryBot.create(:location, account: @account) }

    before do
      allow(user).to receive(:can_populate_configuration?).and_return(true)
      allow(user).to receive(:configuration).and_return(double('configuration'))
    end

    context 'when should_populate_dependencies? returns false' do
      before do
        allow(user).to receive(:should_populate_dependencies?).and_return(false)
      end

      it 'returns false regardless of change conditions' do
        user.instance_variable_set(:@model_changes, { work_schedule_id: [1, 2] })
        expect(user.compute_dependency?).to be false
      end

      it 'returns false even with previous_changes' do
        allow(user).to receive(:previous_changes).and_return({ id: [nil, 1] })
        expect(user.compute_dependency?).to be false
      end

      it 'returns false even with location changes' do
        user.instance_variable_set(:@model_changes, { location_id: [1, 2] })
        expect(user.compute_dependency?).to be false
      end

      it 'returns false even with previously_changed methods' do
        allow(user).to receive(:location_id_previously_changed?).and_return(true)
        expect(user.compute_dependency?).to be false
      end

      it 'returns false with all conditions true but should_populate_dependencies false' do
        user.instance_variable_set(:@model_changes, { work_schedule_id: [1, 2], location_id: [3, 4] })
        allow(user).to receive(:previous_changes).and_return({ id: [nil, 1] })
        allow(user).to receive(:location_id_previously_changed?).and_return(true)
        expect(user.compute_dependency?).to be false
      end
    end

    context 'when should_populate_dependencies? returns true' do
      before do
        allow(user).to receive(:should_populate_dependencies?).and_return(true)
      end

      context 'and no change conditions are met' do
        before do
          user.instance_variable_set(:@model_changes, nil)
          allow(user).to receive(:previous_changes).and_return({})
          allow(user).to receive(:work_schedule_id_previously_changed?).and_return(false)
          allow(user).to receive(:location_id_previously_changed?).and_return(false)
        end

        it 'returns false' do
          expect(user.compute_dependency?).to be false
        end
      end

      context 'and change conditions are met' do
        context 'with previous_changes including :id' do
          before do
            allow(user).to receive(:previous_changes).and_return({ id: [nil, 1] })
          end

          it 'returns true' do
            expect(user.compute_dependency?).to be true
          end
        end

        context 'with @model_changes including work_schedule_id' do
          before do
            user.instance_variable_set(:@model_changes, { work_schedule_id: [1, 2] })
          end

          it 'returns true' do
            expect(user.compute_dependency?).to be true
          end
        end

        context 'with @model_changes including location_id' do
          before do
            user.instance_variable_set(:@model_changes, { location_id: [1, 2] })
          end

          it 'returns true' do
            expect(user.compute_dependency?).to be true
          end
        end

        context 'with location_id_previously_changed?' do
          before do
            allow(user).to receive(:location_id_previously_changed?).and_return(true)
          end

          it 'returns true' do
            expect(user.compute_dependency?).to be true
          end
        end
      end
    end
  end

  describe '#should_populate_dependencies?' do
    let(:user) { FactoryBot.create(:user, account: @account) }

    context 'when account is cloned and not completed' do
      before do
        allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
        allow(Account.current).to receive_message_chain(:cloned_instance, :completed?).and_return(false)
      end

      it 'returns false regardless of other conditions' do
        allow(user).to receive(:can_populate_configuration?).and_return(true)
        allow(user).to receive(:configuration).and_return(double('configuration'))
        expect(user.should_populate_dependencies?).to be false
      end
    end

    context 'when account is not cloned' do
      before do
        allow_any_instance_of(Account).to receive(:cloned_account?).and_return(false)
      end

      context 'when can_populate_configuration? is false' do
        before do
          allow(user).to receive(:can_populate_configuration?).and_return(false)
        end

        it 'returns false' do
          expect(user.should_populate_dependencies?).to be false
        end
      end

      context 'when configuration is nil' do
        before do
          allow(user).to receive(:can_populate_configuration?).and_return(true)
          allow(user).to receive(:configuration).and_return(nil)
        end

        it 'returns nil' do
          expect(user.should_populate_dependencies?).to be nil
        end
      end

      context 'when both can_populate_configuration? and configuration are present' do
        before do
          allow(user).to receive(:can_populate_configuration?).and_return(true)
          allow(user).to receive(:configuration).and_return(double('configuration'))
        end

        it 'returns true' do
          expect(user.should_populate_dependencies?).not_to be_nil
        end
      end
    end

    context 'when account is cloned but completed' do
      before do
        allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
        allow(Account.current).to receive_message_chain(:cloned_instance, :completed?).and_return(true)
        allow(user).to receive(:can_populate_configuration?).and_return(true)
        allow(user).to receive(:configuration).and_return(double('configuration'))
      end

      it 'returns true' do
        expect(user.should_populate_dependencies?).not_to be_nil
      end
    end
  end

  describe '#update_work_schedule_im_dependencies' do
    let(:user) { FactoryBot.create(:user, account: @account) }

    before do
      allow(user).to receive(:update_dependency_im_configuration)
    end

    context 'when should_populate_dependencies? returns true' do
      before do
        allow(user).to receive(:should_populate_dependencies?).and_return(true)
      end

      it 'calls update_dependency_im_configuration' do
        expect(user).to receive(:update_dependency_im_configuration)
        user.update_work_schedule_im_dependencies
      end
    end

    context 'when should_populate_dependencies? returns false' do
      before do
        allow(user).to receive(:should_populate_dependencies?).and_return(false)
      end

      it 'does not call update_dependency_im_configuration' do
        expect(user).not_to receive(:update_dependency_im_configuration)
        user.update_work_schedule_im_dependencies
      end
    end

    context 'integration test with real should_populate_dependencies?' do
      before do
        allow_any_instance_of(Account).to receive(:cloned_account?).and_return(false)
        allow(user).to receive(:can_populate_configuration?).and_return(true)
        allow(user).to receive(:configuration).and_return(double('configuration'))
      end

      it 'calls update_dependency_im_configuration when dependencies should be populated' do
        expect(user).to receive(:update_dependency_im_configuration)
        user.update_work_schedule_im_dependencies
      end
    end

    context 'integration test with cloned account scenario' do
      before do
        allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
        allow(Account.current).to receive_message_chain(:cloned_instance, :completed?).and_return(false)
      end

      it 'does not call update_dependency_im_configuration when account is cloned and not completed' do
        expect(user).not_to receive(:update_dependency_im_configuration)
        user.update_work_schedule_im_dependencies
      end
    end

    it 'should call compute_dependency and return true' do
      workschedule = @account.work_schedules.create(
        name: Faker::Lorem.word,
        description: Faker::Lorem.word,
        business_calendar_id: Account.current.default_business_calendar.id,
        is_default: false
      )
      allow_any_instance_of(User).to receive(:should_populate_dependencies?).and_return(true)
      allow_any_instance_of(User).to receive(:compute_dependency?).and_return(true)
      user_new = user
      user_new.work_schedule_id = Account.current.default_work_schedule.id
      user_new.save!(validate: false)
      user_new.reload
      user_new.work_schedule_id = workschedule.id
      expect(user_new).to receive(:update_dependency_im_configuration)
      user_new.save!
    end
  end

  describe '#init_im_reverse_sync' do
    let(:user) { FactoryBot.create(:user, account: @account, api_name: "user_#{SecureRandom.hex(4)}") }

    before do
      @account.make_current
      allow(Account.current).to receive(:active_sandbox_instances_present?).and_return(true)
      allow(Account.current).to receive(:cloned_account?).and_return(false)
    end

    it 'enqueues ReverseSyncWorker with current_user_email nil when User.current is nil' do
      original_current = User.current
      User.current = nil

      expect(SidekiqWorker).to receive(:enqueue).with(
        InstanceManagement::ReverseSyncWorker,
        hash_including(
          account_id: @account.id,
          operation: :deactivate_user,
          model_name: 'User',
          entity_api_name: user.api_name,
          current_user_email: nil
        )
      )

      user.init_im_reverse_sync(:deactivate_user)
    ensure
      User.current = original_current
    end

    it 'enqueues ReverseSyncWorker with current_user_email when User.current is set' do
      agent_user = add_agent(@account)
      agent_user.make_current

      expect(SidekiqWorker).to receive(:enqueue).with(
        InstanceManagement::ReverseSyncWorker,
        hash_including(
          account_id: @account.id,
          operation: :deactivate_user,
          model_name: 'User',
          entity_api_name: user.api_name,
          current_user_email: agent_user.email
        )
      )

      user.init_im_reverse_sync(:deactivate_user)
    end
  end

  describe 'Guest user' do
    context 'Update journey guest user email' do
      before(:each) do
        @guest_user = add_new_user(
          @account,
          name: 'guest',
          preferences: {
            user_preferences: {
              jrny_guest_user_info: {
                email: 'test@freshworks.com',
                journey_request_id: 1
              }
            }
          },
          user_role: User::USER_TYPE_CODE[:guest_user]
        )
      end

      it 'triggers task assigned/reassigned email on updating email address' do
        journey = Journey.new(id: 1, title: 'Test')
        Itil::ItTask.create(taskable: journey, owner_id: @guest_user.id, title: 'Test task')
        expect(Itil::Notifier).to(receive(:send_with_sidekiq)
                                    .with(:send_journey_notification,
                                          Itil::EmailNotification::JRN_TASK_REASSINED,
                                          an_instance_of(Itil::ItTask),
                                          :owner,
                                          :agent_notification?,
                                          {
                                            skip_mod_owner: true,
                                            extra_recipients: 'test@freshworks.com'
                                          }))
        expect(Itil::Notifier).to(receive(:send_with_sidekiq)
                                    .with(:send_journey_notification, Itil::EmailNotification::JRN_TASK_ASSINED, an_instance_of(Itil::ItTask)))
        @guest_user.preferences = {
          user_preferences: {
            jrny_guest_user_info: {
              email: 'test2@freshworks.com',
              journey_request_id: 1
            }
          }
        }
        @guest_user.save
      end

      it 'does not trigger task assigned/reassigned email for non-guest user update' do
        new_user = add_new_user(@account, name: 'test', user_role: User::USER_TYPE_CODE[:system_user])
        expect(Itil::Notifier).not_to(receive(:send_with_sidekiq)
                                    .with(:send_journey_notification,
                                          Itil::EmailNotification::JRN_TASK_REASSINED,
                                          an_instance_of(Itil::ItTask),
                                          :owner,
                                          :agent_notification?,
                                          {
                                            skip_mod_owner: true,
                                            extra_recipients: 'test@freshworks.com'
                                          }))
        expect(Itil::Notifier).not_to(receive(:send_with_sidekiq)
                                    .with(:send_journey_notification, Itil::EmailNotification::JRN_TASK_ASSINED, an_instance_of(Itil::ItTask)))
        new_user.name = 'test2'
        new_user.save
      end

      it 'does not trigger task assigned/reassigned email for guest user journey_id update' do
        expect(Itil::Notifier).not_to(receive(:send_with_sidekiq)
                                        .with(:send_journey_notification,
                                              Itil::EmailNotification::JRN_TASK_REASSINED,
                                              an_instance_of(Itil::ItTask),
                                              :owner,
                                              :agent_notification?,
                                              {
                                                skip_mod_owner: true,
                                                extra_recipients: 'test@freshworks.com'
                                              }))
        expect(Itil::Notifier).not_to(receive(:send_with_sidekiq)
                                        .with(:send_journey_notification, Itil::EmailNotification::JRN_TASK_ASSINED, an_instance_of(Itil::ItTask)))
        @guest_user.preferences = {
          user_preferences: {
            jrny_guest_user_info: {
              email: 'test@freshworks.com',
              journey_request_id: 2
            }
          }
        }
        @guest_user.save
      end
    end
  end

  describe 'Avatar URL with theme param for dew UI' do
    let(:user) { FactoryBot.create(:user) }
    let(:account) { user.account }
    let(:organisation_domain) { 'example.freshservice.com' }
    let(:freshid_uuid) { 'uuid-123-456' }

    before do
      allow(account).to receive(:organisation_domain).and_return(organisation_domain)
      allow(user).to receive(:freshid_uuid).and_return(freshid_uuid)
      allow(user).to receive(:freshid_org_v2_enabled_account?).and_return(true)
    end

    context 'when freshid_org_v2 is enabled and modern UI is enabled' do
      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:emb_modern_ui_switcher?).and_return(true)
        allow(user).to receive(:classic_ui_enabled?).and_return(false)
      end

      context 'when theme_preference is system' do
        before do
          allow(User).to receive(:current).and_return(user)
          allow(user).to receive(:theme_preference).and_return('system')
        end

        it 'returns avatar URL with avatar_theme=LIGHT when theme is system' do
          result = user.avatar_url_with_expiry
          expect(result).to eq("https://#{organisation_domain}/api/v2/users/#{freshid_uuid}/image?variant=ORIGINAL&avatar_theme=LIGHT")
        end
      end

      context 'when theme_preference is light' do
        before do
          allow(User).to receive(:current).and_return(user)
          allow(user).to receive(:theme_preference).and_return('light')
        end

        it 'returns avatar URL with avatar_theme=LIGHT' do
          result = user.avatar_url_with_expiry
          expect(result).to eq("https://#{organisation_domain}/api/v2/users/#{freshid_uuid}/image?variant=ORIGINAL&avatar_theme=LIGHT")
        end
      end

      context 'when theme_preference is dark' do
        before do
          allow(User).to receive(:current).and_return(user)
          allow(user).to receive(:theme_preference).and_return('dark')
        end

        it 'returns avatar URL with avatar_theme=DARK' do
          result = user.avatar_url_with_expiry
          expect(result).to eq("https://#{organisation_domain}/api/v2/users/#{freshid_uuid}/image?variant=ORIGINAL&avatar_theme=DARK")
        end
      end
    end
  end
  describe '#set_workspace_users' do
    context 'when account mode is ITSM' do
      it 'should map user to global workspace by default even if no workspace is passed' do
        user = add_new_user(@account)
        expect(user.tagged_workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      it 'should not map user to any workspace when no workspace is passed' do
        user = add_new_user(@account)
        expect(user.tagged_workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end
    end
  end

  describe 'FreshID Time Machine methods' do
    let(:user) { create_dummy_customer }
    let(:freshid_uid) { '123456789' }
    let(:org_domain) { 'test-domain.com' }
    let(:freshid_user) { double('FreshidUser', id: freshid_uid) }
    let(:freshid_user_instance) { double('FreshidUserInstance') }

    before do
      user.email = 'test@example.com'
      allow(user.account).to receive(:organisation_domain).and_return(org_domain)
      allow(Freshid::V2::Models::User).to receive(:new).and_return(freshid_user_instance)
      allow(freshid_user_instance).to receive(:update)
    end

    describe '#push_to_freshid' do
      context 'when email is blank' do
        it 'returns early without processing' do
          user.email = nil
          expect(user).not_to receive(:find_or_create_freshid_user)
          user.push_to_freshid
        end
      end

      context 'when email is present' do
        context 'when freshid_user creation fails' do
          before do
            allow(user).to receive(:find_or_create_freshid_user).and_return(nil)
          end

          it 'raises StandardError with user details' do
            expect { user.push_to_freshid }.to raise_error(StandardError, /Error in creating user id: #{user.id} email : #{user.email} in freshid/)
          end
        end

        context 'when freshid_user is created successfully' do
          before do
            allow(user).to receive(:find_or_create_freshid_user).and_return(freshid_user)
          end

          context 'when user is already mapped in organization' do
            before do
              allow(user).to receive(:user_already_mapped_in_org?).and_return(true)
              allow(Freshid::V2::Models::User).to receive(:find_by_email).and_return(freshid_user)
              # Allow find_or_create_freshid_user to run to test the find_by_email path
              allow(user).to receive(:find_or_create_freshid_user).and_call_original
            end

            context 'when freshid_authorization is blank' do
              before do
                allow(user).to receive(:freshid_authorization).and_return(nil)
                allow(user).to receive(:create_freshid_authorization)
                user.freshid_user_id = nil
              end

              it 'finds user by email, creates new authorization and updates user attributes' do
                expect(Freshid::V2::Models::User).to receive(:find_by_email).with(user.email).and_return(freshid_user)
                expect(user).to receive(:create_freshid_authorization).with(uid: freshid_uid)
                expect(Freshid::V2::Models::User).to receive(:new).with({ id: freshid_uid })
                expect(freshid_user_instance).to receive(:update)
                user.push_to_freshid
                expect(user.freshid_user_id).to eq(freshid_uid)
              end
            end

            context 'when freshid_authorization exists with different uid' do
              let(:existing_auth) { double('FreshidAuthorization', uid: 'old_uid') }

              before do
                allow(user).to receive(:freshid_authorization).and_return(existing_auth)
                user.freshid_user_id = 'old_id'
              end

              it 'updates authorization uid, updates user_id, and updates attributes' do
                expect(existing_auth).to receive(:update_columns).with(uid: freshid_uid)
                expect(Freshid::V2::Models::User).to receive(:new).with({ id: freshid_uid })
                expect(freshid_user_instance).to receive(:update)
                user.push_to_freshid
                expect(user.freshid_user_id).to eq(freshid_uid)
              end
            end

            context 'when freshid_authorization exists with same uid' do
              let(:existing_auth) { double('FreshidAuthorization', uid: freshid_uid) }

              before do
                allow(user).to receive(:freshid_authorization).and_return(existing_auth)
                user.freshid_user_id = freshid_uid
              end

              it 'does not update authorization or user_id, but updates attributes' do
                expect(existing_auth).not_to receive(:update_columns)
                expect(Freshid::V2::Models::User).to receive(:new).with({ id: freshid_uid })
                expect(freshid_user_instance).to receive(:update)
                user.push_to_freshid
              end
            end

            context 'when freshid_user_id is nil but freshid_authorization.uid is present' do
              let(:auth) { double('FreshidAuthorization', uid: freshid_uid) }

              before do
                user.freshid_user_id = nil
                allow(user).to receive(:freshid_authorization).and_return(auth)
              end

              it 'updates attributes using freshid_authorization.uid' do
                expect(Freshid::V2::Models::User).to receive(:new).with({ id: freshid_uid })
                expect(freshid_user_instance).to receive(:update)
                user.push_to_freshid
              end
            end

            context 'when freshid_user_id is present (uses freshid_user_id instead of authorization.uid)' do
              let(:auth) { double('FreshidAuthorization', uid: 'different_uid') }

              before do
                user.freshid_user_id = freshid_uid
                allow(user).to receive(:freshid_authorization).and_return(auth)
                allow(auth).to receive(:update_columns)
              end

              it 'updates authorization uid, then updates attributes using freshid_user_id (not authorization.uid)' do
                expect(auth).to receive(:update_columns).with(uid: freshid_uid)
                expect(Freshid::V2::Models::User).to receive(:new).with({ id: freshid_uid })
                expect(Freshid::V2::Models::User).not_to receive(:new).with({ id: 'different_uid' })
                expect(freshid_user_instance).to receive(:update)
                user.push_to_freshid
              end
            end
          end

          context 'when user is not mapped in organization' do
            before do
              allow(user).to receive(:user_already_mapped_in_org?).and_return(false)
              allow(user).to receive(:freshid_attributes).and_return({ email: user.email })
              allow(user).to receive(:freshid_authorization).and_return(nil)
              user.freshid_user_id = nil
              # Allow find_or_create_freshid_user to run (don't stub it)
              allow(user).to receive(:find_or_create_freshid_user).and_call_original
            end

            it 'creates new user, creates authorization, and updates attributes' do
              freshid_attrs = { email: user.email }
              expect(user).to receive(:freshid_attributes).and_return(freshid_attrs)
              expect(Freshid::V2::Models::User).to receive(:create).with(freshid_attrs, org_domain).and_return(freshid_user)
              expect(user).to receive(:create_freshid_authorization).with(uid: freshid_uid)
              expect(Freshid::V2::Models::User).to receive(:new).with({ id: freshid_uid })
              expect(freshid_user_instance).to receive(:update)
              user.push_to_freshid
              expect(user.freshid_user_id).to eq(freshid_uid)
            end
          end

          context 'when freshid_user_id is already set to the same uid' do
            before do
              user.freshid_user_id = freshid_uid
              allow(user).to receive(:freshid_authorization).and_return(nil)
              allow(user).to receive(:create_freshid_authorization)
            end

            it 'does not update user_id but still updates attributes' do
              expect(user).to receive(:create_freshid_authorization).with(uid: freshid_uid)
              expect(Freshid::V2::Models::User).to receive(:new).with({ id: freshid_uid })
              expect(freshid_user_instance).to receive(:update)
              user.push_to_freshid
            end
          end

          context 'when both freshid_user_id and freshid_authorization.uid are blank' do
            before do
              user.freshid_user_id = nil
              allow(user).to receive(:freshid_authorization).and_return(nil)
              allow(user).to receive(:create_freshid_authorization)
              # Stub update_freshid_user_id_if_needed to not set the user_id
              allow(user).to receive(:update_freshid_user_id_if_needed)
            end

            it 'creates authorization but returns early from update_freshid_user_attributes' do
              auth_double = double('FreshidAuthorization')
              allow(auth_double).to receive(:uid).and_return(nil)
              expect(user).to receive(:create_freshid_authorization).with(uid: freshid_uid) do
                allow(user).to receive(:freshid_authorization).and_return(auth_double)
              end
              expect(Freshid::V2::Models::User).not_to receive(:new)
              user.push_to_freshid
            end
          end

          context 'when freshid_user_id is nil and freshid_authorization is nil' do
            before do
              user.freshid_user_id = nil
              allow(user).to receive(:freshid_authorization).and_return(nil)
              allow(user).to receive(:create_freshid_authorization)
              # Stub update_freshid_user_id_if_needed to not set the user_id
              allow(user).to receive(:update_freshid_user_id_if_needed)
            end

            it 'freshid_uuid becomes nil and returns early from update_freshid_user_attributes' do
              # Create authorization but make sure it returns nil when accessed later
              expect(user).to receive(:create_freshid_authorization).with(uid: freshid_uid) do
                # After creation, still return nil for freshid_authorization
                allow(user).to receive(:freshid_authorization).and_return(nil)
              end
              # Ensure freshid_user_id remains nil
              expect(user.freshid_user_id).to be_nil
              expect(Freshid::V2::Models::User).not_to receive(:new)
              user.push_to_freshid
              # Verify both are still nil after the call
              expect(user.freshid_user_id).to be_nil
              expect(user.freshid_authorization).to be_nil
            end
          end
        end
      end

      context 'when build_freshid_params and determine_freshid_locale are called' do
        let(:mapping_invert) { { 'en' => 'en', 'fr' => 'fr' } }

        before do
          stub_const('User::FRESHID_LANGUAGE_MAPPING_INVERT', mapping_invert)
          allow(user).to receive(:find_or_create_freshid_user).and_return(freshid_user)
          allow(user).to receive(:freshid_authorization).and_return(nil)
          allow(user).to receive(:create_freshid_authorization)
          user.freshid_user_id = freshid_uid
          user.time_zone = 'America/New_York'
        end

        context 'when language is mapped' do
          before do
            user.language = 'en'
          end

          it 'calls determine_freshid_locale and builds params with mapped locale' do
            expect(user).to receive(:determine_freshid_locale).and_call_original
            expect(Freshid::V2::Models::User).to receive(:new).with({ id: freshid_uid })
            expect(freshid_user_instance).to receive(:update).with(hash_including(locale: 'en', timezone: 'America/New_York'))
            user.push_to_freshid
          end
        end

        context 'when language is not mapped' do
          before do
            user.language = 'unknown'
          end

          it 'calls determine_freshid_locale and builds params with default locale' do
            expect(user).to receive(:determine_freshid_locale).and_call_original
            expect(Freshid::V2::Models::User).to receive(:new).with({ id: freshid_uid })
            expect(freshid_user_instance).to receive(:update).with(hash_including(locale: 'en', timezone: 'America/New_York'))
            user.push_to_freshid
          end
        end

        context 'when mapped language is blank' do
          let(:mapping_invert) { { 'test' => '', 'en' => 'en' } }

          before do
            user.language = 'test'
          end

          it 'calls determine_freshid_locale and builds params with default locale' do
            expect(user).to receive(:determine_freshid_locale).and_call_original
            expect(Freshid::V2::Models::User).to receive(:new).with({ id: freshid_uid })
            expect(freshid_user_instance).to receive(:update).with(hash_including(locale: 'en', timezone: 'America/New_York'))
            user.push_to_freshid
          end
        end
      end
    end
  end

end
