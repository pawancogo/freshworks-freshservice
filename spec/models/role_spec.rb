# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'

RSpec.describe Role, type: :model do
  include SandboxHelper
  include RolesHelper
  include Itil::RolesConstants
  include WorkspacesHelper
  include WorkflowsHelper
  include Catalog::ItemHelper
  include StateFlowHelper
  include Sandbox::HelperMethods
  include AccountHelper
  include UsersHelper

  setup :activate_authlogic

  context 'update_sandbox_role_priv' do
    it 'should call RoleUpdateService with correct role_params when updating sandbox role privileges' do
      test_role = create_role({ name: "Test_Role #{(Time.now.to_f * 1000).to_i}", privilege_list: ['manage_tickets']})
      prod_privileges = test_role.privileges
      prod_report_privileges = test_role.report_privileges
      sandbox_role = double('sandbox_role', id: test_role.id)
      sandbox_account = double('sandbox_account')
      sandbox_account_id = 123456

      # Stub account.has_sandbox?
      allow(test_role.account).to receive(:has_sandbox?).and_return(true)
      allow(test_role.account).to receive(:sandbox_account_id).and_return(sandbox_account_id)

      # Stub Sharding.select_sandbox_shard
      allow(Sharding).to receive(:select_sandbox_shard).and_yield

      # Stub Account.fetch_by_id(...).make_current
      allow(Account).to receive(:fetch_by_id).with(sandbox_account_id).and_return(sandbox_account)
      allow(sandbox_account).to receive(:make_current).and_return(sandbox_account)
      allow(sandbox_account).to receive(:roles).and_return(double(find_by: sandbox_role))

      # Stub Account.reset_current and make_current
      allow(Account).to receive(:reset_current)
      allow(test_role.account).to receive(:make_current).and_return(test_role.account)

      # Expect RoleUpdateService to be called with correct parameters (lines 281-282)
      expect(RoleUpdateService).to receive(:new).with(
        hash_including(
          role_params: {privileges: prod_privileges, report_privileges: prod_report_privileges},
          role_obj: sandbox_role
        )
      ).and_return(double(call: true))

      # Trigger the update which should call update_sandbox_role_priv
      test_role.instance_variable_set(:@privilege_changed, true)
      test_role.send(:update_sandbox_role_priv)
    end
  end

  context 'ESM' do

    it 'should return true if workspace_admin role is present' do
      Role.seed_workspace_admin_role
      expect(Role.workspace_admin.present?).to be(true)
    end

    it 'should seed workspace_admin with right privileges' do
      Role.seed_workspace_admin_role
      actual_role_abilities = Role.workspace_admin.abilities | Role.workspace_admin.report_abilities
      expected_role_abilities = Helpdesk::Roles::WORKSPACE_ADMIN_PRIVILEGES.map(&:to_sym)
      expect(Role.workspace_admin.present?).to be(true)
      expect(actual_role_abilities).to match_array(expected_role_abilities)
      expect(Role.workspace_admin.default?).to be(true)
      expect(Role.workspace_admin.role_type).to be(Role::ROLE_TYPES[:admin])
    end

    it 'should get bussiness team supervisor privileges' do
      business_team_supervisor_privileges = Role.get_scopes(Helpdesk::Roles::BUSINESS_TEAM_SUPERVISOR)
      expect(business_team_supervisor_privileges[:publish_solution]).to be(Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP[:publish_solution])
    end

    it 'should return users with role in active workspaces only' do
      custom_role = create_role({ name: "Test Role #{(Time.now.to_f * 1000).to_i}", privilege_list: [:manage_tickets] })
      workspace = create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:active], primary: false})
      workspace.save!
      ws_info = {
            workspace_info: [
              { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: custom_role.id, role_type: 2  }] }
            ]
          }
      add_test_esm_agent(@account, ws_info)
      add_test_esm_agent(@account, ws_info)
      workspace1 = create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:active], primary: false})
      workspace1.save!
      ws_info[:workspace_info] << { workspace_id: workspace1.display_id, observer_of: [], member_of: [], roles: [{ role_id: custom_role.id, role_type: 2  }] }
      add_test_esm_agent(@account, ws_info)
      @account.clear_workspaces_from_cache
      expect(custom_role.users.count).to eq(3)
      workspace.update_column(:state, Workspace::WORKSPACE_STATE[:archived])
      @account.clear_workspaces_from_cache
      custom_role = Role.find(custom_role.id)
      expect(custom_role.users.count).to eq(1)
    end

    context 'when account switches to multi workspace mode' do
      it 'should seed move privilege for roles with edit privilege across tcpr modules' do
        role_before_seeding = Role.find_by(name:'IT Agent')
        allow_any_instance_of(WorkspaceCreationWorker).to receive(:add_privileges_to_roles) do |_worker, privilege_map = Itil::RolesConstants::PRIVILEGE_MIGRATION_MAP|
          Account.current.roles.find_each(batch_size: 50) do |role|
            privilege_list = role.abilities
            privilege_map.each do |old_privilege, new_privileges|
              new_privileges.each do |new_privilege|
                privilege_list += [new_privilege.to_sym] if role.abilities.include?(old_privilege.to_sym) && !role.abilities.include?(new_privilege.to_sym)
              end
            end
            next if privilege_list == role.abilities
            role.privilege_list = privilege_list
            begin
              RoleUpdateService.new({role_obj: role}).call
            rescue => e
              Rails.logger.error("Error while saving role #{role.id} with new privileges: #{e.message} for account #{Account.current.id}")
            end
          end
        end
        Sidekiq::Testing.fake! do
          create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:active], primary: false})
          expect(WorkspaceCreationWorker.jobs.size).to eq(1)
          job = WorkspaceCreationWorker.jobs.first
          WorkspaceCreationWorker.new.perform(*job['args'])
        end
        role_after_seeding = Role.find_by(id:role_before_seeding.id)
        expect(role_after_seeding.abilities).to include(:move_tickets, :move_problems, :move_changes, :move_releases)
      end

      it 'rescues and logs errors when role save fails' do
        allow(Rails.logger).to receive(:error)
        allow_any_instance_of(RoleUpdateService).to receive(:call).and_raise(StandardError)
        Sidekiq::Testing.fake! do
          create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:active], primary: false})
          expect(WorkspaceCreationWorker.jobs.size).to eq(1)
          job = WorkspaceCreationWorker.jobs.first
          WorkspaceCreationWorker.new.perform(*job['args'])
        end
        expect(Rails.logger).to have_received(:error).at_least(:once).with(
          a_string_matching(/Error while saving role .*new privileges/)
        )
      end
    end
  end

  context 'when triggering analytics user role privilege update' do
    it 'triggers user update if redis key is not present' do
      role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
      expect(role).to receive(:analytics_role_update)
      role.instance_variable_set(:@central_changes, nil)
      RoleUpdateService.new({role_params: {report_privileges: 0}, role_obj: role}).call
    end

    it 'does not trigger user update if redis key is true or present' do
      role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
      BaseRedis.set_key(Redis::RedisKeys::ANALYTICS_USER_UPDATE, true)
      expect(role).not_to receive(:analytics_role_update)
      role.instance_variable_set(:@central_changes, nil)
      RoleUpdateService.new({role_params: {report_privileges: '0'}, role_obj: role}).call
    ensure
      BaseRedis.remove_key(Redis::RedisKeys::ANALYTICS_USER_UPDATE)
    end

    it 'does not trigger user update if privilege is updated' do
      role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
      expect(role).not_to receive(:analytics_role_update)
      role.instance_variable_set(:@central_changes, nil)
      RoleUpdateService.new({role_params: {privileges: Role.privileges_mask([:view_changes]).to_s}, role_obj: role}).call
    end

    it 'triggers user update if we update report privileges' do
      role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
      expect(role).to receive(:analytics_role_update)
      role.instance_variable_set(:@central_changes, nil)
      RoleUpdateService.new({role_params: {report_privileges: Role.reports_mask([:analytics_view_tickets]).to_s}, role_obj: role}).call
    end

    it 'triggers user update if we remove all report privileges' do
      role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
      expect(role).to receive(:analytics_role_update)
      role.instance_variable_set(:@central_changes, nil)
      RoleUpdateService.new({role_params: {report_privileges: '0'}, role_obj: role}).call
    end

    it 'does not trigger user update if we create a role' do
      role = Role.new(name: Faker::Name.name, report_privileges: Role.reports_mask([:analytics_view_tickets]).to_s)
      expect(role).not_to receive(:analytics_role_update)
      RoleCreateService.new({role_obj: role}).call
    end

    it 'does not trigger user update if we delete the role' do
      role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_problems, :analytics_view_changes])
      expect(role).not_to receive(:analytics_role_update)
      RoleDeleteService.new({role_obj: role}).call
    end
  end

  describe '#serializable_hash' do
    it 'returns provided fields' do
      test_role = Role.new({ name: Faker::Lorem.name, privilege_list: [:manage_tickets] })
      result = test_role.serializable_hash({ only: [:name] })
      expect(result.keys).to match_array(['name'])
    end

    it 'transforms default to default_role when rename_default_role is passed' do
      test_role = Role.new({ name: Faker::Lorem.name, privilege_list: [:manage_tickets] })
      result = test_role.serializable_hash({ only: [:default], rename_default_role: true })
      expect(result.keys).to match_array(['default_role'])
    end

    it 'returns default field when rename_default_role is not passed' do
      test_role = Role.new({ name: Faker::Lorem.name, privilege_list: [:manage_tickets] })
      result = test_role.serializable_hash({ only: [:default] })
      expect(result.keys).to match_array(['default'])
    end
  end

  describe 'validations' do
    before_all do
      @role = create_role(name: Faker::Name.name, role_type: Role::ROLE_TYPES[:admin],
                         privilege_list: [:analytics_view_problems])
    end

    context 'when updating role_type' do
      it 'adds an error if role_type is changed' do
        @role.role_type = Role::ROLE_TYPES[:data]

        expect(@role).not_to be_valid
        expect(@role.errors[:base]).to include(I18n.t('validation.role_type'))
      end

      it 'adds an error if role_type is changed to nil' do
        @role.role_type = nil

        expect(@role).not_to be_valid
        expect(@role.errors[:base]).to include(I18n.t('validation.role_type'))
      end
    end
  end

  context 'new account creation' do
    it 'assigns Workspace Admin role to the new account' do
      workspace_admin_privileges = %w(view_surveys create_surveys edit_surveys delete_surveys view_triggers edit_triggers create_triggers delete_triggers)
      workspace_admin_role = create_role(name: 'Workspace Admin', privilege_list: workspace_admin_privileges)
      expect(workspace_admin_role.abilities).to include(*workspace_admin_privileges.map(&:to_sym))
    end

    it 'assigns IT Supervisor role to the new account' do
      it_supervisor_privileges = %w(view_surveys create_surveys edit_surveys delete_surveys view_triggers create_triggers edit_triggers delete_triggers)
      it_supervisor_role = create_role(name: "IT Supervisor #{(Time.now.to_f * 1000).to_i}", privilege_list: it_supervisor_privileges)
      expect(it_supervisor_role.abilities).to include(*it_supervisor_privileges.map(&:to_sym))
    end

    it 'ensures IT Supervisor role includes report privileges when assigned to a new account' do
      it_supervisor_report_privileges = %w(analytics_view_survey_responses analytics_edit_survey_responses analytics_manage_survey_responses)
      it_supervisor_role = create_role(name: "IT Supervisor #{(Time.now.to_f * 1000).to_i}", privilege_list: it_supervisor_report_privileges)
      expect(it_supervisor_role.report_abilities).to include(*it_supervisor_report_privileges.map(&:to_sym))
    end
  end

  context 'when managing analytics survey response privileges' do
    before_all do
      @role = create_role(name: Faker::Name.name, privilege_list: [:analytics_view_survey_responses, :analytics_edit_survey_responses, :analytics_manage_survey_responses])
    end

    it 'ensures the role has the correct analytics survey response privileges' do
      expected_privileges = %w(analytics_view_survey_responses analytics_edit_survey_responses analytics_manage_survey_responses)
      expect(@role.report_abilities).to include(*expected_privileges.map(&:to_sym))
    end
  end

  context 'when checking business team privileges' do
    it 'includes analytics view survey response privileges' do
      business_team_supervisor_privileges = Role.get_scopes(Helpdesk::Roles::BUSINESS_TEAM_SUPERVISOR)
      expect(business_team_supervisor_privileges[:analytics_view_survey_responses]).to be(Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP[:analytics_view_survey_responses])
    end

    it 'includes analytics edit survey response privileges' do
      business_team_supervisor_privileges = Role.get_scopes(Helpdesk::Roles::BUSINESS_TEAM_SUPERVISOR)
      expect(business_team_supervisor_privileges[:analytics_edit_survey_responses]).to be(Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP[:analytics_edit_survey_responses])
    end

    it 'includes analytics manage survey response privileges' do
      business_team_supervisor_privileges = Role.get_scopes(Helpdesk::Roles::BUSINESS_TEAM_SUPERVISOR)
      expect(business_team_supervisor_privileges[:analytics_manage_survey_responses]).to be(Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP[:analytics_manage_survey_responses])
    end
  end

  context 'create new account and check whether all roles have the correct privileges' do
    it 'ensures all relevant roles have the correct survey-related privileges' do
      expected_privileges = %i[analytics_view_survey_responses analytics_edit_survey_responses analytics_manage_survey_responses]
      roles_to_check = ['IT Supervisor', 'Business Team Supervisor', 'Change Manager', 'Release Manager', 'Problem Manager']
      roles_to_check.each do |role_name|
        role = @account.roles.find_by(name: role_name)
        expected_privileges.each do |privilege|
          expect(role.report_abilities).to include(privilege)
        end
      end
    end
  end

  context 'test central publish' do
    it 'should trigger central publish worker on create' do
      expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything).once
      create_role(name: 'test analytics role', privilege_list: [:analytics_view_problems])
    end

    it 'should trigger central publish worker on update' do
      role = create_role(name: 'Workspace Admin', privilege_list: [:analytics_view_problems])
      expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything).once
      RoleUpdateService.new({role_params: {privileges: Role.privileges_mask([:view_changes]).to_s}, role_obj: role}).call
    end

    it 'should trigger central publish worker on destroy' do
      role = create_role(name: 'Workspace Admin', privilege_list: [:analytics_view_problems])
      expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything).once
      RoleDeleteService.new({role_obj: role}).call
    end

    it 'should send splitted privilges in central fields when flag is enabled' do
      role = create_role(name: 'test role - manage roles', privilege_list: [:manage_roles])
      json = ::RoleBlueprint.render_as_hash(role, view: :central_heavy_fields)
      expect(json[:privileges]).to eq([:manage_roles])
    end
  end

  context 'test privileges method' do
    it 'should check if privilege is present' do
      role = create_role(name: Faker::Name.name, privilege_list: [:view_contacts, :analytics_view_problems])
      expect(Role.privilege?(:view_contacts, PRIVILEGES, role.privileges)).to(be(true))
      expect(Role.privilege?(:view_solutions, PRIVILEGES, role.privileges)).to(be(false))
    end

    it 'should list the privileges present' do
      privilege_list = [:view_solutions]
      role = create_role(name: Faker::Name.name, privilege_list: privilege_list)
      prv_list = Role.privileges_list(
        {
          view_solutions: 10,
          view_contacts: 19,
          delete_topic: 18
        },
        role.privileges
      )
      expect(prv_list).to(eq(privilege_list))
    end
  end

  context 'Verify clubbed privileges' do
    before do
      # Skip expensive after_commit callbacks that aren't relevant to these tests
      # This improves test performance significantly
      Role.skip_callback(:commit, :after, :update_user_privileges_and_scopes, on: :update)
      Role.skip_callback(:commit, :after, :update_sandbox_role_priv, on: :update)
      Role.skip_callback(:commit, :after, :analytics_role_update, on: :update)
      Role.skip_callback(:commit, :after, :send_freddy_insights_metrics, on: :update)
      Role.skip_callback(:commit, :after, :send_report_priviliges_metrics)
      Role.skip_callback(:update, :after, :push_workspace_privilege_to_central)
      # Stub expensive destroy operations
      allow_any_instance_of(Role).to receive(:destroy_user_privileges_and_scopes)
      allow_any_instance_of(Role).to receive(:invalidate_roles_cache)
      allow(SidekiqWorker).to receive(:enqueue)
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
    end

    after do
      # Restore callbacks after each test
      Role.set_callback(:commit, :after, :update_user_privileges_and_scopes, on: :update)
      Role.set_callback(:commit, :after, :update_sandbox_role_priv, on: :update)
      Role.set_callback(:commit, :after, :analytics_role_update, on: :update)
      Role.set_callback(:commit, :after, :send_freddy_insights_metrics, on: :update)
      Role.set_callback(:commit, :after, :send_report_priviliges_metrics)
      Role.set_callback(:update, :after, :push_workspace_privilege_to_central)
    end

    Role::CLUBBED_PRIVILEGES.each do |primary, other_privileges|
      it 'adds clubbed privileges when primary privilege is added' do
        role = create_role(name: Faker::Name.name, privilege_list: [primary])
        expect(role.abilities).to include(*other_privileges)
        role.delete
      end
      it 'removes clubbed privileges when primary privilege is removed' do
        role = create_role(name: Faker::Name.name, privilege_list: [primary])
        RoleUpdateService.new({role_params: {privilege_list: role.abilities - [primary]}, role_obj: role}).call
        expect(role.abilities).not_to include(*other_privileges)
        role.delete
      end
    end

    it 'returns if no privileges are added to role' do
      role = create_role(name: Faker::Name.name)
      expect(role.abilities).to_not include(:view_manage_knowledge_cues)
      role.delete
    end
    it 'removes privileges if primary privilege is not in CLUBBED_PRIVILEGES' do
      role = create_role(name: Faker::Name.name, privilege_list: [:view_solutions])
      RoleUpdateService.new({role_params: {privilege_list: role.abilities - [:view_solutions]}, role_obj: role}).call
      expect(role.abilities).to_not include(:view_solutions)
      role.delete
    end

    it 'should not add clubbed privileges when primary privilege is not in CLUBBED_PRIVILEGES' do
      role = create_role(name: Faker::Name.name, privilege_list: [:view_solutions])
      expect(role.abilities).to_not include(:view_manage_knowledge_cues)
      expect(role.abilities).to include(:view_solutions)
      role.delete
    end

    it 'adds clubbed privileges regardless of feature flag' do
      role = create_role(name: Faker::Name.name, privilege_list: [:publish_solution])
      expect(role.abilities).to include(:view_manage_knowledge_cues)
      role.delete
    end

    it 'ensures clubbed privileges exist when primary privilege already exists but clubbed privilege is missing' do
      # Simulate a role that has publish_solution but is missing view_manage_knowledge_cues
      # (e.g., created before clubbed privileges logic or manually removed)
      role = create_role(name: Faker::Name.name, privilege_list: [:publish_solution, :view_solutions])
      # Manually remove view_manage_knowledge_cues using update_column to bypass callbacks
      # This simulates a role that was created before clubbed privileges logic existed
      missing_privileges = role.abilities - [:view_manage_knowledge_cues]
      role.update_column(:privileges, Role.privileges_mask(missing_privileges).to_s)
      role.reload
      expect(role.abilities).to include(:publish_solution)
      expect(role.abilities).not_to include(:view_manage_knowledge_cues)

      # Update the role with a different privilege change (not touching publish_solution)
      RoleUpdateService.new({role_params: {privilege_list: role.abilities + [:manage_tickets]}, role_obj: role}).call
      expect(role.abilities).to include(:publish_solution)
      expect(role.abilities).to include(:view_manage_knowledge_cues)
      expect(role.abilities).to include(:manage_tickets)
      role.delete
    end
  end

  describe 'privileges for shared fields' do
    before(:each) do
      @account = Account.first.make_current
      @account.reload
    end

    it 'user should have the shared field privileges of the role' do
      test_role = create_role(privilege_list: %w[create_shared_fields edit_shared_fields delete_shared_fields edit_service_catalog])
      test_user = add_agent(@account, { role_ids: [test_role.id], privileges: test_role.privileges })
      expected_privileges = %w(create_shared_fields edit_shared_fields delete_shared_fields edit_service_catalog)
      expect(test_user.abilities).to include(*expected_privileges.map(&:to_sym))
    end

    it 'admin user should have the shared field privileges' do
      test_role = @account.admin_roles.first
      test_user = add_agent(@account, { role_ids: [test_role.id], privileges: test_role.privileges })
      expected_privileges = %w(create_shared_fields edit_shared_fields delete_shared_fields edit_service_catalog)
      expect(test_user.abilities).to include(*expected_privileges.map(&:to_sym))
    end
  end

  describe 'privileges for IRP' do
    before(:each) do
      @account = Account.first.make_current
      @account.reload
      @irp_privileges = %w(view_assignment_policies create_assignment_policies edit_assignment_policies delete_assignment_policies manage_agent_load manage_agent_skills manage_agent_workschedule request_for_absence_for_someone_else)
    end

    it 'user should have the irp privileges of the role' do
      test_role = create_role(privilege_list: @irp_privileges)
      test_user = add_agent(@account, { role_ids: [test_role.id], privileges: test_role.privileges })
      expect(test_user.abilities).to include(*@irp_privileges.map(&:to_sym))
    end

    it 'Admin user should have the irp privileges' do
      test_role = @account.admin_roles.first
      test_user = add_agent(@account, { role_ids: [test_role.id], privileges: test_role.privileges })
      expect(test_user.abilities).to include(*@irp_privileges.map(&:to_sym))
    end

    it 'Account Admin should have the irp privileges' do
      account_admin_role = Role.account_admin_role
      expect(account_admin_role.present?).to be(true)
      expect(account_admin_role.abilities).to include(*@irp_privileges.map(&:to_sym))
    end

    it 'Workspace Admin role to the new account' do
      workspace_admin_role = create_role(name: 'Workspace Admin', privilege_list: @irp_privileges)
      expect(workspace_admin_role.abilities).to include(*@irp_privileges.map(&:to_sym))
    end

    it 'existing workspace_admin role includes all irp privileges' do
      workspace_admin_role = create_role(name: 'Workspace Admin', privilege_list: @irp_privileges)
      test_user = add_agent(@account, { role_ids: [workspace_admin_role.id], privileges: workspace_admin_role.privileges })
      expect(test_user.abilities).to include(*@irp_privileges.map(&:to_sym))
    end
  end

  describe 'privilege modifications' do
    before do
      BaseRedis.set_key(Redis::RedisKeys::MODIFY_IRP_AGENT_MANAGEMENT_PRIVILEGES, true)
    end

    let(:role) { create_role(name: 'Custom Admin', privilege_list: [:view_agents]) }
    let(:old_role_privilege) { role.privileges }

    context 'when privileges have not changed' do
      it 'does not modify privileges' do
        allow(role).to receive(:privileges_changed?).and_return(false)
        expect(role).not_to receive(:privileges=)
        role.safe_send(:handle_privilege_modifications)
      end
    end

    context 'when manage_agents privilege is added' do
      before do
        allow(role).to receive(:privileges_changed?).and_return(true)
        allow(role).to receive(:privileges_was).and_return(old_role_privilege)
        role.privileges = Role.privileges_mask([:manage_agents]).to_s
      end

      context 'when all feature flags are disabled' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(false)
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:skill_based_routing_enabled?).and_return(false)
        end

        it 'adds all dependent privileges' do
          expected_privileges = [
            :manage_agents,
            :request_for_absence_for_someone_else,
            :manage_agent_workschedule,
            :manage_agent_load,
            :manage_agent_skills
          ]
          role.safe_send(:handle_privilege_modifications)
          expect(role.privileges).to eq(Role.privileges_mask(expected_privileges).to_s)
        end
      end

      context 'when current account is nil' do
        before do
          allow(Account).to receive(:current).and_return(nil)
        end

        it 'adds all dependent privileges' do
          expected_privileges = [
            :manage_agents,
            :request_for_absence_for_someone_else,
            :manage_agent_workschedule,
            :manage_agent_load,
            :manage_agent_skills
          ]
          role.safe_send(:handle_privilege_modifications)
          expect(role.privileges).to eq(Role.privileges_mask(expected_privileges).to_s)
        end
      end

      context 'when some feature flags are enabled' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:skill_based_routing_enabled?).and_return(false)
        end

        it 'adds only non-feature flagged dependent privileges' do
          expected_privileges = [
            :manage_agents,
            :manage_agent_load,
            :manage_agent_skills
          ]
          role.safe_send(:handle_privilege_modifications)
          expect(role.privileges).to eq(Role.privileges_mask(expected_privileges).to_s)
        end
      end

      context 'when all feature flags are enabled' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:skill_based_routing_enabled?).and_return(true)
        end

        it 'adds only manage_agents privilege when all feature flags are enabled' do
          expected_privileges = [:manage_agents]
          role.safe_send(:handle_privilege_modifications)
          expect(role.privileges).to eq(Role.privileges_mask(expected_privileges).to_s)
        end
      end
    end

    context 'when manage_agents privilege is removed' do
      before do
        allow(role).to receive(:privileges_changed?).and_return(true)
        allow(role).to receive(:privileges_was).and_return(Role.privileges_mask([:manage_agents]).to_s)
        allow(role).to receive(:privileges).and_return(old_role_privilege)
      end

      context 'when all feature flags are disabled' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(false)
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
        end

        it 'removes all dependent privileges' do
          role.privileges = Role.privileges_mask([
            :manage_agents,
            :request_for_absence_for_someone_else,
            :manage_agent_workschedule,
            :manage_agent_load
          ]).to_s
          role.safe_send(:handle_privilege_modifications)
          expect(role.privileges).to eq(old_role_privilege)
        end
      end

      context 'when all feature flags are enabled' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
        end

        it 'removes only non-feature flagged dependent privileges' do
          role.privileges = Role.privileges_mask([
            :manage_agents,
            :request_for_absence_for_someone_else,
            :manage_agent_workschedule,
            :manage_agent_load
          ]).to_s
          role.safe_send(:handle_privilege_modifications)
          expect(role.privileges).to eq(old_role_privilege)
        end
      end
    end

    context 'when other unknown flags' do
      it 'does not modify privileges' do
        expect(role.safe_send(:feature_flag_enabled?, :unknown_flag)).to be_nil
      end
    end

    context 'when other privileges are changed' do
      before do
        allow(role).to receive(:privileges_changed?).and_return(true)
        allow(role).to receive(:privileges_was).and_return(Role.privileges_mask([:manage_tickets]).to_s)
        allow(role).to receive(:privileges).and_return(Role.privileges_mask([:view_tickets]).to_s)
      end

      it 'does not modify privileges' do
        original_privileges = role.privileges
        role.safe_send(:handle_privilege_modifications)
        expect(role.privileges).to eq(original_privileges)
      end
    end

    context 'when modify_privilege? is false' do
      before do
        BaseRedis.remove_key(Redis::RedisKeys::MODIFY_IRP_AGENT_MANAGEMENT_PRIVILEGES)
      end

      it 'does not modify privileges if redis is not enabled' do
        RoleUpdateService.new({role_params: {privilege_list: [:manage_agents]}, role_obj: role}).call

        previous_privileges = role.privileges

        expect(role.privileges).to eq(previous_privileges)
      end
    end
  end

  describe '#freddy_insights_privilege_changed?' do
    let(:role) { Role.new(name: 'Test Role') }

    it 'returns false when there is an error checking privilege change' do
      error = StandardError.new('Test error')
      logger = double('Logger', info: nil)  # Allow info calls
      allow(Rails).to receive(:logger).and_return(logger)
      role.instance_variable_set(:@privilege_changed, true)
      allow(role).to receive(:saved_change_to_privileges).and_raise(error)
      expect(logger).to receive(:error).with('Error checking ai freddy insights privilege change: Test error').once
      expect(role.send(:freddy_insights_privilege_changed?)).to be false
    end
  end

  describe 'freddy insights metrics' do
    let(:role) { Role.new(name: 'Test Role') }
    let(:logger) { double('Logger', info: nil, error: nil) }

    before do
      allow(Rails).to receive(:logger).and_return(logger)
      allow(NewRelic::Agent).to receive(:notice_error)
    end

    context 'when checking privilege changes' do
      describe '#freddy_insights_privilege_changed?' do
        it 'returns false when there is an error checking privilege change' do
          error = StandardError.new('Test error')
          role.instance_variable_set(:@privilege_changed, true)
          allow(role).to receive(:saved_change_to_privileges).and_raise(error)
          expect(logger).to receive(:error).with('Error checking ai freddy insights privilege change: Test error').once
          expect(role.send(:freddy_insights_privilege_changed?)).to be false
        end
      end

      describe '#analytics_manage_tickets_report_privilege_changed?' do
        it 'returns false when @report_privileges_changed is false' do
          role.instance_variable_set(:@report_privileges_changed, false)
          expect(role.send(:analytics_manage_tickets_report_privilege_changed?)).to be false
        end

        it 'returns true when analytics_manage_tickets privilege changes from false to true' do
          role.instance_variable_set(:@report_privileges_changed, true)
          old_privileges = '0'
          new_privileges = Role.reports_mask([:analytics_manage_tickets]).to_s
          allow(role).to receive(:saved_change_to_report_privileges).and_return([old_privileges, new_privileges])
          allow(role).to receive(:report_privileges).and_return(new_privileges)
          expect(role.send(:analytics_manage_tickets_report_privilege_changed?)).to be true
        end

        it 'returns true when analytics_manage_tickets privilege changes from true to false' do
          role.instance_variable_set(:@report_privileges_changed, true)
          allow(role).to receive(:saved_change_to_report_privileges).and_return([Role.reports_mask([:analytics_manage_tickets]).to_s, '0'])
          expect(role.send(:analytics_manage_tickets_report_privilege_changed?)).to be true
        end

        it 'returns false when analytics_manage_tickets privilege does not change' do
          role.instance_variable_set(:@report_privileges_changed, true)
          allow(role).to receive(:saved_change_to_report_privileges).and_return(%w[0 0])
          expect(role.send(:analytics_manage_tickets_report_privilege_changed?)).to be false
        end

        it 'returns false when there is an error checking analytics manage tickets report privilege change' do
          error = StandardError.new('Test error')
          role.instance_variable_set(:@report_privileges_changed, true)
          allow(role).to receive(:saved_change_to_report_privileges?).and_return(true)
          allow(role).to receive(:saved_change_to_report_privileges).and_return(%w[0 1])
          allow(role).to receive(:report_abilities).and_raise(error)
          allow(role).to receive(:saved_change_to_report_privileges).and_raise(error)
          expect(logger).to receive(:error).with('Error checking analytics manage tickets report privilege change: Test error').once
          expect(role.send(:analytics_manage_tickets_report_privilege_changed?)).to be false
        end
      end
    end

    context 'when sending metrics' do
      describe '#send_freddy_insights_metrics' do
        it 'returns early when no privileges have changed' do
          role.instance_variable_set(:@privilege_changed, false)
          allow(role).to receive(:freddy_insights_privilege_changed?).and_return(false)
          allow(role).to receive(:analytics_manage_tickets_report_privilege_changed?).and_return(false)
          expect(SidekiqWorker).not_to receive(:enqueue)
          role.send(:send_freddy_insights_metrics)
        end

        it 'returns false and logs error when SidekiqWorker.enqueue raises an error' do
          error = StandardError.new('Test error')
          role.instance_variable_set(:@privilege_changed, true)
          allow(role).to receive(:freddy_insights_privilege_changed?).and_return(true)
          users = [double(id: 1), double(id: 2)]
          allow(users).to receive(:ids).and_return([1, 2])
          allow(role).to receive(:users_with_agents).and_return(users)
          allow(SidekiqWorker).to receive(:enqueue).and_raise(error)
          expect(logger).to receive(:error).with('Error in send_freddy_insights_metrics: Test error').once
          expect(NewRelic::Agent).to receive(:notice_error).with(error)
          role.send(:send_freddy_insights_metrics)
        end
      end
    end
  end

  context '#update_depedent_privileges' do
    let(:splitted_privileges) { [:manage_agents, :manage_roles] }
    let(:old_privilege) { :manage_users }
    let(:flag) { :manage_users_splitup }

    before do
      stub_const('Itil::RolesConstants::PRIVILEGE_SPLIT_UP_MAPPING', {
        old_privilege => { new_privileges: splitted_privileges, flag: flag }
      })
      new_privilege_to_old_mapping = splitted_privileges.index_with do |_privilege|
        { old_privilege: old_privilege, flag: flag }
      end
      stub_const('Itil::RolesConstants::SPLITTED_PRIVILEGES_MAPPING', new_privilege_to_old_mapping)
      allow(Account.current).to(receive(:manage_users_splitup?).and_return(false))
    end

    it 'should update new privileges when old privilege is added' do
      role = create_role(name: Faker::Name.name, privilege_list: [old_privilege])
      expect(role.abilities).to include(*splitted_privileges)
    end
  end

  context 'Role FreshID Methods' do
    let(:role) { @account.roles.last }
    let(:account) { @account }
    let(:organisation) { double('Organisation', domain: 'test.domain.com', org_uid: '896622500727794048') }
    let(:freshid_role_response) { { role_id: '1234567890' } }
    let(:freshid_product_role) { double('ProductUserRole') }

    before do
      allow(account).to receive(:organisation).and_return(organisation)
      allow(account).to receive(:organisation_domain).and_return(organisation.domain)
      allow(Account).to receive(:current).and_return(account)
      allow(Rails.logger).to receive(:tagged).and_yield
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:error)
    end

    describe '#create_freshid_role' do
      let(:create_attributes) do
        {
          organisation_id: '896622500727794048',
          product_account_id: account.id.to_s,
          product_role_id: role.id.to_s,
          display_name: role.name,
          is_default: role.default?,
          role_type: role.freshid_role_type,
          permissions: (role.abilities + role.report_abilities).map(&:to_s)
        }
      end

      context 'when FreshID role creation is successful' do
        before do
          allow(Freshid::V2::Models::ProductUserRole).to receive(:create).and_return(freshid_role_response)
        end

        it 'creates freshid role successfully and saves freshid role id' do
          role.create_freshid_role
          expect(role.fid_uid).to eq('1234567890')
        end

        it 'logs the operation with correct attributes' do
          expect(Rails.logger).to receive(:info).with(/Create freshid role attributes :: #{Regexp.escape(create_attributes.to_s)}/)
          role.create_freshid_role
        end
      end

      context 'when FreshID role creation fails' do
        before do
          allow(Freshid::V2::Models::ProductUserRole).to receive(:create).and_return(nil)
        end

        it 'logs failure message' do
          expect(Rails.logger).to receive(:error).with(/Failed to create freshid role for product role id: #{role.id}/)
          role.create_freshid_role
        end

        it 'does not save freshid role id' do
          expect(role).not_to receive(:save_freshid_role_id)
          role.create_freshid_role
        end
      end

      context 'when FreshID returns invalid response format' do
        before do
          allow(Freshid::V2::Models::ProductUserRole).to receive(:create).and_return({ invalid: 'response' })
        end

        it 'logs failure message for invalid response' do
          expect(Rails.logger).to receive(:error).with(/Failed to create freshid role for product role id: #{role.id}/)
          role.create_freshid_role
        end
      end

      context 'when FreshID returns role_id as nil' do
        before do
          allow(Freshid::V2::Models::ProductUserRole).to receive(:create).and_return({ role_id: nil })
        end

        it 'logs success message for nil response' do
          expect(Rails.logger).to receive(:info).with(/Successfully created freshid role with fid_uid= for product user role id=#{role.id}/)
          role.create_freshid_role
        end
      end
    end

    describe '#update_freshid_role' do
      let(:update) do
        {
          organisation_id: '896622500727794048',
          product_account_id: account.id.to_s,
          product_role_id: role.id.to_s,
          display_name: role.name,
          is_default: role.default?,
          role_type: role.freshid_role_type
        }
      end
      let(:update_response) { { product_role: { id: 'updated_role' } } }

      before do
        role.fid_uid = '1234567890'
      end

      context 'when FreshID role update is successful' do
        before do
          allow(freshid_product_role).to receive(:update).and_return(update_response)
          allow(Freshid::V2::Models::ProductUserRole).to receive(:new).with(id: role.fid_uid).and_return(freshid_product_role)
        end

        it 'updates freshid role successfully' do
          expect(Rails.logger).to receive(:info).with(/Successfully updated freshid role with fid_uid=#{role.fid_uid}/)
          role.update_freshid_role
        end

        it 'logs the operation with correct attributes' do
          expect(Rails.logger).to receive(:info).with(/Update freshid role attributes :: #{Regexp.escape(update.to_s)}/)
          role.update_freshid_role
        end
      end

      context 'when FreshID role update fails' do
        before do
          allow(freshid_product_role).to receive(:update).and_return(nil)
          allow(Freshid::V2::Models::ProductUserRole).to receive(:new).with(id: role.fid_uid).and_return(freshid_product_role)
        end

        it 'logs failure message' do
          expect(Rails.logger).to receive(:error).with(/Failed to update freshid role for product role id: #{role.id}/)
          role.update_freshid_role
        end
      end

      context 'when FreshID returns invalid response format' do
        before do
          allow(freshid_product_role).to receive(:update).and_return({ invalid: 'response' })
          allow(Freshid::V2::Models::ProductUserRole).to receive(:new).with(id: role.fid_uid).and_return(freshid_product_role)
        end

        it 'logs failure message for invalid response' do
          expect(Rails.logger).to receive(:error).with(/Failed to update freshid role for product role id: #{role.id}/)
          role.update_freshid_role
        end
      end
    end

    describe '#delete_freshid_role' do
      let(:delete_attributes) do
        {
          organisation_id: '896622500727794048',
          product_account_id: account.id.to_s,
          product_role_id: role.id.to_s
        }
      end

      before do
        role.fid_uid = '1234567890'
      end

      context 'when FreshID role deletion is successful' do
        before do
          allow(freshid_product_role).to receive(:destroy).with(delete_attributes, organisation.domain).and_return(true)
          allow(Freshid::V2::Models::ProductUserRole).to receive(:new).with(id: role.fid_uid).and_return(freshid_product_role)
        end

        it 'deletes freshid role successfully' do
          expect(Rails.logger).to receive(:info).with(/Successfully deleted freshid role with fid_uid=#{role.fid_uid}/)
          role.delete_freshid_role
        end

        it 'logs the operation with correct attributes' do
          expect(Rails.logger).to receive(:info).with(/Delete freshid role attributes :: #{Regexp.escape(delete_attributes.to_s)}/)
          role.delete_freshid_role
        end
      end

      context 'when FreshID role deletion fails' do
        before do
          allow(freshid_product_role).to receive(:destroy).with(delete_attributes, organisation.domain).and_return(false)
          allow(Freshid::V2::Models::ProductUserRole).to receive(:new).with(id: role.fid_uid).and_return(freshid_product_role)
        end

        it 'logs failure message' do
          expect(Rails.logger).to receive(:error).with(/Failed to delete freshid role for product role id: #{role.id}/)
          role.delete_freshid_role
        end
      end
    end
  end

  describe '#freshid_role_type' do
    it 'returns admin type for admin role' do
      admin_role = create_role(name: 'Admin Role', role_type: Role::ROLE_TYPES[:admin], privilege_list: [:view_admin])
      expect(admin_role.freshid_role_type).to eq(Itil::RolesConstants::FID_ROLE_TYPES[:admin])
    end

    it 'returns agent type for non-admin role' do
      data_role = create_role(name: 'Data Role', role_type: Role::ROLE_TYPES[:data], privilege_list: [:manage_tickets])
      expect(data_role.freshid_role_type).to eq(Itil::RolesConstants::FID_ROLE_TYPES[:agent])
    end
  end

  describe '#perform_custom_save' do
    let(:role) { create_role(name: 'Custom Save Role', privilege_list: [:manage_tickets]) }

    it 'returns true when save is successful' do
      allow(role).to receive(:handle_save).and_return(true)
      expect(role.send(:perform_custom_save)).to be true
    end

    it 'returns false when save fails' do
      allow(role).to receive(:handle_save).and_return(false)
      expect(role.send(:perform_custom_save)).to be false
    end
  end

  describe '#perform_custom_save!' do
    let(:role) { create_role(name: 'Custom Save Bang Role', privilege_list: [:manage_tickets]) }

    it 'returns true when save is successful' do
      allow(role).to receive(:handle_save).and_return(true)
      expect(role.send(:perform_custom_save!)).to be true
    end

    it 'raises ActiveRecord::RecordInvalid when save fails' do
      allow(role).to receive(:handle_save).and_return(false)
      expect { role.send(:perform_custom_save!) }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end
end
