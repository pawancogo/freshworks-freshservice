# frozen_string_literal: false
require 'spec_helper'

RSpec.describe WorkspacePrivilege, type: :model do
  include WorkspaceHelper

  include EmailHelper
  include UsersHelper
  include RolesHelper
  include GroupHelper

  describe 'destroy_pending_group_approvals' do

    before_all do
      @agent_workspace = create_workspaces
      @test_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: @agent_workspace.display_id, observer_of: [], member_of: [], roles: [] }])
    end

    it 'should cancel pending group approvals when workspace_privilege is destroyed' do
      user_id, workspace_id = Faker::Number.number(digits: 5).to_i, Faker::Number.between(from: 2, to: 25)
      workspace_privilege = FactoryBot.build_stubbed(:workspace_privilege, user_id: user_id, workspace_id: workspace_id)
      approval_actions = ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_addition, :member_leader_addition, :observer_addition, :observer_leader_addition)
      pending_approvals = []
      approval_actions.each do |approval_action|
        pending_approvals << FactoryBot.create(:approval_module_mapping, actionable_id: Faker::Number.number(digits: 5).to_i, actionable_type: 'Group', approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], workspace_id: workspace_id, actionable_data: user_id, actionable_method: approval_action)
      end
      workspace_privilege.send(:destroy_pending_group_approvals)
      pending_approvals.each do |pending_approval|
        expect(pending_approval.reload.cancelled?).to be(true)
      end
    end
  end

  describe 'update manage_restricted_field_group_placeholders' do
    it 'should update manage_restricted_field_group_placeholders in hr workspace' do
      new_ws = create_workspaces({ primary: false, name: 'HR' })
      test_role = create_role(privilege_list: %w[manage_restricted_field_group_placeholders])
      ws_info = {
        workspace_info: [
          { workspace_id: new_ws.display_id, observer_of: [], member_of: [], roles:[{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      expect(user.abilities.include?(:manage_restricted_field_group_placeholders)).to be(true)
    ensure
      new_ws.destroy
    end
  end

  describe 'clear_filters_cache' do
    before_all do
      @agent_workspace = create_workspaces
    end

    it 'skips clear_filters_cache on create' do
      workspace_privilege = WorkspacePrivilege.new(user_id: @agent.id, workspace_id: @agent_workspace.display_id, skip_clear_filters_cache_callback: true)
      expect(workspace_privilege).to_not receive(:clear_filters_cache)
      workspace_privilege.save
    end

    it 'calls clear_filters_cache on destroy' do
      workspace_privilege = WorkspacePrivilege.new(user_id: @agent.id, workspace_id: @agent_workspace.display_id)
      expect(workspace_privilege).to receive(:clear_filters_cache)
      workspace_privilege.destroy
    end

    it 'calls clear_filters_cache on update' do
      workspace_privilege = WorkspacePrivilege.create(user_id: @agent.id, workspace_id: @agent_workspace.display_id)
      expect(workspace_privilege).to receive(:clear_filters_cache)
      workspace_privilege.update(leader: 1)
    end
  end

  describe 'update agent update_at in case of workspace privilege update' do
    it 'should update agent updated_at' do
      expect_any_instance_of(WorkspacePrivilege).to receive(:push_parent_entity_changes_to_central)
      FactoryBot.create(:workspace_privilege, user: @agent, workspace: FactoryBot.build_stubbed(:workspace))
    end
  end

  describe 'workspace_role' do
    before_all do
      @agent_workspace = create_workspaces
    end

    it 'returns nil for invalid role name' do
      workspace_privilege = WorkspacePrivilege.create(user_id: @agent.id, workspace_id: @agent_workspace.display_id)
      expect(workspace_privilege.workspace_role('invalid role name')).to eq(nil)
    end
  end

  describe '#revoke_business_supervisor_role' do
    let(:user) { FactoryBot.build_stubbed(:user) }
    let(:workspace) { FactoryBot.build_stubbed(:workspace) }
    let(:workspace_privilege) do
      FactoryBot.build_stubbed(:workspace_privilege, user: user, workspace_id: workspace.id)
    end

    def create_user_role(role_name)
      role_hash = { user_id: user.id, workspace_id: workspace.id, role_id: Role.find_by(name: role_name).id }
      RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user}).call
    end

    it 'destroys the business supervisor role if exists' do
      user_role = create_user_role(Itil::RolesConstants::B_TEAM_SUPERVISOR)
      workspace_privilege.revoke_business_supervisor_role
      expect(UserRole.exists?(user_role.id)).to be(false)
    end

    it 'does not raise an error when business supervisor role does not exist' do
      expect { workspace_privilege.revoke_business_supervisor_role }.not_to raise_error
    end

    it 'does not destroy any other roles' do
      create_user_role(Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME)
      workspace_privilege.revoke_business_supervisor_role
      expect(UserRole.where(user_id: user.id, workspace_id: workspace.id).count).to eq(1)
    end
  end

  describe '#clear_workspace_manager_cache' do
    before(:each) do
      @agent_workspace = create_workspaces
    end

    let(:cache_key) { Workspaces::Managers::Cache::CACHE_KEYS[:sole_manager_workspaces_mapping] }
    let(:mocked_old_cache_value) { { 1 => [1, 2] } }
    let(:mocked_new_cache_value) { { 1 => [3, 4] } }

    before do
      allow(Agent).to(receive(:all_sole_workspace_managers).and_return(mocked_old_cache_value, mocked_new_cache_value))
    end

    def expect_cache_burst
      old_value = Workspaces::Managers::Cache.sole_manager_workspaces
      yield
      new_value = Workspaces::Managers::Cache.sole_manager_workspaces
      expect(old_value).to eq(mocked_old_cache_value)
      expect(new_value).to eq(mocked_new_cache_value)
    end

    shared_examples 'cache burst scenarios' do
      it 'clears the cache for workspace manager roles' do
        expect_cache_burst { subject }
      end
    end

    context 'manager creation' do
      subject { WorkspacePrivilege.create(user_id: @agent.id, workspace_id: @agent_workspace.display_id, leader: 1) }
      include_examples 'cache burst scenarios'
    end

    context 'updation - promotion' do
      let(:workspace_privilege) { WorkspacePrivilege.create(user_id: @agent.id, workspace_id: @agent_workspace.display_id) }
      subject { workspace_privilege.update(leader: true) }
      include_examples 'cache burst scenarios'
    end

    context 'updation - demotion' do
      let(:workspace_privilege) { WorkspacePrivilege.create(user_id: @agent.id, workspace_id: @agent_workspace.display_id, leader: true) }
      subject { workspace_privilege.update(leader: false) }
      include_examples 'cache burst scenarios'
    end

    context 'deletion' do
      let(:workspace_privilege) { WorkspacePrivilege.create(user_id: @agent.id, workspace_id: @agent_workspace.display_id, leader: true) }
      subject { workspace_privilege.destroy }
      include_examples 'cache burst scenarios'
    end

    context 'non-manager deletion' do
      let(:workspace_privilege) { WorkspacePrivilege.create(user_id: @agent.id, workspace_id: @agent_workspace.display_id) }
      it 'should not clear the cache for non-manager deletion' do
        old_value = Workspaces::Managers::Cache.sole_manager_workspaces
        workspace_privilege.destroy
        new_value = Workspaces::Managers::Cache.sole_manager_workspaces
        expect(old_value).to eq(mocked_old_cache_value)
        expect(new_value).to eq(mocked_old_cache_value)
      end
    end

    context 'creating non-manager' do
      it 'should not clear the cache for creating non-manager' do
        old_value = Workspaces::Managers::Cache.sole_manager_workspaces
        WorkspacePrivilege.create(user_id: @agent.id, workspace_id: @agent_workspace.display_id)
        new_value = Workspaces::Managers::Cache.sole_manager_workspaces
        expect(old_value).to eq(mocked_old_cache_value)
        expect(new_value).to eq(mocked_old_cache_value)
      end
    end
  end

  describe 'callbacks' do
    context 'on create' do
      context 'when the account mode is msp', account_mode: :msp do
        context 'when the user is an agent' do
          let(:user) { add_test_agent(@account) }
          before do
            user.workspace_privileges.destroy_all
          end
          let(:ws_info) do
            [
              { workspace: @account.global_workspace_from_cache, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
            ]
          end

          context 'when the agent has play_god_admin privilege' do
            let(:role) { create_role({privilege_list: [:admin_tasks]}) }
            it "adds the agent's email domain to the redis set of admin email domains", testId: '61758890' do
              expect(BaseRedis).to receive(:sadd).with(Redis::RedisKeys.key(:admin_email_domains, @account.id), user.email_domain)
              add_user_to_workspace(user, ws_info)
            end
          end

          context 'when the agent does not have play_god_admin privilege' do
            let(:role) { create_role({privilege_list: [:view_locations]}) }

            it "does not add the agent's email domain to the redis set of admin email domains" do
              expect(BaseRedis).not_to receive(:sadd).with(Redis::RedisKeys.key(:admin_email_domains, @account.id), user.email_domain)
              add_user_to_workspace(user, ws_info)
            end
          end
        end

        context 'when the user is a contact' do
          let(:user) { add_new_user(@account) }
          let(:role) { create_role({privilege_list: [:ticket_workspace_head]}) }
          let(:ws_info) do
            [
              { workspace: @account.global_workspace_from_cache, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data]  }] }
            ]
          end

          it "does not add the agent's email domain to the redis set of admin email domains" do
            expect(BaseRedis).not_to receive(:sadd).with(Redis::RedisKeys.key(:admin_email_domains, @account.id), user.email_domain)
            add_user_to_workspace(user, ws_info)
          end
        end
      end
    end

    context 'on update' do
      context 'when the account mode is msp', account_mode: :msp do
        context 'when the user is an agent' do
          let(:ws_info) do
            {
              workspace_info: [
                { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
              ]
            }
          end

          context 'when the agent has play_god_admin privilege' do
            let(:role) { create_role({privilege_list: [:admin_tasks]}) }
            let!(:user) { add_test_agent(@account, role: role.id) }

            context 'when other privileges are added to admin_tasks' do
              let(:new_role) { create_role({privilege_list: [:admin_tasks, :view_locations]}) }
              let(:new_ws_info) do
                [
                  { workspace: @account.global_workspace_from_cache, observer_of: [], member_of: [], roles: [{ role_id: new_role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
                ]
              end

              it "adds the agent's email domain to the redis set of admin email domains" do
                expect(BaseRedis).to receive(:sadd).with(Redis::RedisKeys.key(:admin_email_domains, @account.id), user.email_domain)
                add_user_to_workspace(user, new_ws_info)
              end
            end

            context 'when admin_tasks privilege is removed' do
              let(:ws_privilege) { user.workspace_privileges.find_by(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
              before do
                allow_any_instance_of(WorkspacePrivilege).to receive(:populate_privileges_and_scopes).and_return(true)
              end

              it "enqueues a worker to remove the agent's email domain from the redis set of admin email domains", testId: %w(61758891 61758892 61758894) do
                allow(SidekiqWorker).to receive(:enqueue)
                ws_privilege.update(privileges_adv: { gl: 2**PRIVILEGES[:view_locations], all_g: 0, spec_g: 0, res: 0 })
                expect(SidekiqWorker).to have_received(:enqueue).with(FreshPipe, anything).twice
                expect(SidekiqWorker).to have_received(:enqueue).with(Agents::EmailDomainUpdateWorker, { account_id: @account.id, email_domain: user.email_domain, user_id: user.id })
              end
            end
          end

          context 'when the agent does not have play_god_admin privilege' do
            let(:role) { create_role({privilege_list: [:view_locations]}) }
            let!(:user) { add_test_agent(@account, ws_info) }

            context 'when admin_tasks privilege is added' do
              let(:new_role) { create_role({privilege_list: [:admin_tasks, :view_locations]}) }
              let(:new_ws_info) do
                [
                  { workspace: @account.global_workspace_from_cache, observer_of: [], member_of: [], roles: [{ role_id: new_role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
                ]
              end

              it "adds the agent's email domain to the redis set of admin email domains", testId: '61758893' do
                expect(BaseRedis).to receive(:sadd).with(Redis::RedisKeys.key(:admin_email_domains, @account.id), user.email_domain)
                add_user_to_workspace(user, new_ws_info)
              end
            end

            context 'when other privileges are added' do
              let(:new_role) { create_role({privilege_list: [:manage_locations, :view_locations]}) }
              let(:new_ws_info) do
                [
                  { workspace: @account.global_workspace_from_cache, observer_of: [], member_of: [], roles: [{ role_id: new_role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
                ]
              end

            end
          end
        end

        context 'when the user is a contact' do
          let(:user) { add_new_user(@account) }
          let(:role) { create_role({privilege_list: [:ticket_workspace_head]}) }
          let(:ws_info) do
            [
              { workspace: @account.global_workspace_from_cache, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:data]  }] }
            ]
          end
          it "does not add the agent's email domain to the redis set of admin email domains" do
            expect(BaseRedis).not_to receive(:sadd).with(Redis::RedisKeys.key(:admin_email_domains, @account.id), user.email_domain)
            add_user_to_workspace(user, ws_info)
          end

          it "does not enqueue a worker to remove the agent's email domain from the redis set of admin email domains" do
            expect(SidekiqWorker).not_to receive(:enqueue).with(Agents::EmailDomainUpdateWorker, { account_id: @account.id, email_domain: user.email_domain, user_id: user.id })
            add_user_to_workspace(user, ws_info)
          end
        end
      end
    end

    context 'on destroy' do
      context 'when the account mode is msp', account_mode: :msp do
        context 'when the user is an agent' do
          context 'when the agent has play_god_admin privilege' do
            let(:role) { create_role({privilege_list: [:admin_tasks]}) }
            let(:ws_info) do
              {
                workspace_info: [
                  { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
                ]
              }
            end
            let!(:user) { add_test_agent(@account, ws_info) }

            it "enqueues a worker to remove the agent's email domain from the redis set of admin email domains" do
              allow(SidekiqWorker).to receive(:enqueue).and_return(true)
              user.destroy
              expect(SidekiqWorker).to have_received(:enqueue).with(FreshPipe, anything).exactly(3).times
              expect(SidekiqWorker).to have_received(:enqueue).with(Agents::EmailDomainUpdateWorker, { account_id: @account.id, email_domain: user.email_domain, user_id: user.id })
            end
          end

          context 'when the agent does not have play_god_admin privilege' do
            let(:role) { create_role({privilege_list: [:view_locations]}) }
            let!(:user) { add_test_agent(@account, role: role.id) }

            it "does not enqueue a worker to remove the agent's email domain from the redis set of admin email domains" do
              expect(SidekiqWorker).not_to receive(:enqueue).with(Agents::EmailDomainUpdateWorker, { account_id: @account.id, email_domain: user.email_domain, user_id: user.id })
              user.destroy
            end
          end
        end

        context 'when the user is a contact' do
          let(:user) { add_new_user(@account) }

          it "does not enqueue a worker to remove the agent's email domain from the redis set of admin email domains" do
            expect(SidekiqWorker).not_to receive(:enqueue).with(Agents::EmailDomainUpdateWorker, { account_id: @account.id, email_domain: user.email_domain, user_id: user.id })
            user.destroy
          end
        end
      end
    end
  end

  describe '#freddy_insights_privilege_changed?' do
    include Itil::RolesConstants
    let(:workspace_privilege) { ::WorkspacePrivilege.new }

    it 'returns false when there is an error checking privilege change' do
      error = StandardError.new('Test error')
      logger = double('Logger')
      allow(Rails).to receive(:logger).and_return(logger)
      allow(workspace_privilege).to receive(:saved_change_to_privileges_adv?).and_return(true)
      allow(workspace_privilege).to receive(:saved_change_to_privileges_adv).and_raise(error)
      expect(logger).to receive(:error).with('Error checking workspace freddy insights privilege change: Test error')
      result = workspace_privilege.send(:freddy_insights_privilege_changed?)
      expect(result).to be false
    end

    it 'returns false when there are no privilege changes' do
      allow(workspace_privilege).to receive(:saved_change_to_privileges_adv?).and_return(false)
      expect(workspace_privilege.send(:freddy_insights_privilege_changed?)).to be false
    end

    it 'returns true when ai_freddy_insights privilege is added' do
      old_privileges = { 'gl' => '0', 'all_g' => '0' }
      new_privileges = { 'gl' => (2**PRIVILEGES[:ai_freddy_insights]).to_s, 'all_g' => '0' }
      allow(workspace_privilege).to receive(:saved_change_to_privileges_adv?).and_return(true)
      allow(workspace_privilege).to receive(:saved_change_to_privileges_adv).and_return([old_privileges, new_privileges])
      expect(workspace_privilege.send(:freddy_insights_privilege_changed?)).to be true
    end

    it 'returns true when ai_freddy_insights privilege is removed' do
      old_privileges = { 'gl' => (2**PRIVILEGES[:ai_freddy_insights]).to_s, 'all_g' => '0' }
      new_privileges = { 'gl' => '0', 'all_g' => '0' }
      allow(workspace_privilege).to receive(:saved_change_to_privileges_adv?).and_return(true)
      allow(workspace_privilege).to receive(:saved_change_to_privileges_adv).and_return([old_privileges, new_privileges])
      expect(workspace_privilege.send(:freddy_insights_privilege_changed?)).to be true
    end

    it 'returns false when other privileges change but not ai_freddy_insights' do
      old_privileges = { 'gl' => '0', 'all_g' => '0' }
      new_privileges = { 'gl' => (2**1).to_s, 'all_g' => '0' }
      allow(workspace_privilege).to receive(:saved_change_to_privileges_adv?).and_return(true)
      allow(workspace_privilege).to receive(:saved_change_to_privileges_adv).and_return([old_privileges, new_privileges])
      expect(workspace_privilege.send(:freddy_insights_privilege_changed?)).to be false
    end
  end

  describe 'clear_workspace_manager_cache' do
    before(:each) do
      @agent_workspace = create_workspaces
      @redis_key = Redis::RedisKeys.key(:itam_agent_privileges, Account.current.id)
      @agent_privileges = {view_ci: {}, manage_ci: {all: {ws: [2]}}}
      BaseRedis.hdel(@redis_key, @agent.id)
    end

    it 'calls clear_agent_privileges_cache on destroy' do
      workspace_privilege = WorkspacePrivilege.new(user_id: @agent.id, workspace_id: @agent_workspace.display_id)
      BaseRedis.add_to_hash(@redis_key, @agent.id, @agent_privileges.to_json)
      expect(BaseRedis.hexists(@redis_key, @agent.id)).to eq(true)
      workspace_privilege.destroy
      expect(BaseRedis.hexists(@redis_key, @agent.id)).to eq(false)
    end

    it 'calls remove_agent_group_mapping during destroy when sync is enabled and agent_groups exist' do
      group1 =  create_group(@account, name: 'Test Group 1', description: Faker::Lorem.paragraph)
      group2 =  create_group(@account, name: 'Test Group 2', description: Faker::Lorem.paragraph)
      AgentGroup.create(user: @agent, group: group1, workspace_id: @agent_workspace.display_id)
      AgentGroup.create(user: @agent, group: group2, workspace_id: @agent_workspace.display_id)

      workspace_privilege = WorkspacePrivilege.new(user_id: @agent.id, workspace_id: @agent_workspace.display_id)
      allow(workspace_privilege).to receive(:product_group_sync_enabled?).and_return(true)
      mock_freshid_user = instance_double(Freshid::V2::Models::User)
      allow(Freshid::V2::Models::User).to receive(:new).and_return(mock_freshid_user)
      allow(mock_freshid_user).to receive(:update).and_return(true)
      BaseRedis.add_to_hash(@redis_key, @agent.id, @agent_privileges.to_json)
      expect(BaseRedis.hexists(@redis_key, @agent.id)).to eq(true)
      # clear_user_workspace_association_entities clears all non-global agent_groups (same query as WorkspacePrivilege).
      expected_group_ids = @agent.reload.agent_groups.where.not(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).pluck(:group_id).map(&:to_s)
      expect(workspace_privilege).to receive(:remove_agent_group_mapping).with(expected_group_ids).and_call_original
      expect(mock_freshid_user).to receive(:update).with(
        {}, nil, false, { account_identifier: @account.freshid_account_id.to_s }, {}, { product_group_ids_to_unmap: expected_group_ids }
      ).and_return(true)
      workspace_privilege.destroy
      expect(BaseRedis.hexists(@redis_key, @agent.id)).to eq(false)
      expect(@agent.agent_groups.where(workspace_id: @agent_workspace.display_id).count).to eq(0)
    end

    it 'calls remove_agent_group_mapping during destroy when sync is enabled and agent_groups exist and Freshid API call fails with nil' do
      group1 = create_group(@account, name: 'Test Group 1', description: Faker::Lorem.paragraph)
      AgentGroup.create(user: @agent, group: group1, workspace_id: @agent_workspace.display_id)
      workspace_privilege = WorkspacePrivilege.new(user_id: @agent.id, workspace_id: @agent_workspace.display_id)
      allow(workspace_privilege).to receive(:product_group_sync_enabled?).and_return(true)
      mock_freshid_user = instance_double(Freshid::V2::Models::User)
      allow(Freshid::V2::Models::User).to receive(:new).and_return(mock_freshid_user)
      allow(mock_freshid_user).to receive(:update).and_return(nil)
      BaseRedis.add_to_hash(@redis_key, @agent.id, @agent_privileges.to_json)
      expect(BaseRedis.hexists(@redis_key, @agent.id)).to eq(true)
      expected_group_ids = @agent.reload.agent_groups.where.not(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).pluck(:group_id).map(&:to_s)
      expect(workspace_privilege).to receive(:remove_agent_group_mapping).with(expected_group_ids).and_call_original
      expect(mock_freshid_user).to receive(:update).with(
        {}, nil, false, { account_identifier: @account.freshid_account_id.to_s }, {}, { product_group_ids_to_unmap: expected_group_ids }
      ).and_return(nil)
      workspace_privilege.destroy
      expect(BaseRedis.hexists(@redis_key, @agent.id)).to eq(false)
      expect(@agent.agent_groups.where(workspace_id: @agent_workspace.display_id).count).to eq(0)
    end

    it 'calls clear_agent_privileges_cache on update' do
      workspace_privilege = WorkspacePrivilege.create(user_id: @agent.id, workspace_id: @agent_workspace.display_id)
      BaseRedis.add_to_hash(@redis_key, @agent.id, @agent_privileges.to_json)
      expect(BaseRedis.hexists(@redis_key, @agent.id)).to eq(true)
      workspace_privilege.update(leader: 1)
      expect(BaseRedis.hexists(@redis_key, @agent.id)).to eq(false)
    end
  end

  describe '#assign_workspace_manager_roles' do
    # Classification: High Importance
    # Type: Edge Case
    # Scenario: ESM Cloud type logic for workspace manager role assignment
    # Impact: Core business functionality for role assignment

    let(:user) { instance_double(::User, agent: instance_double(::Agent, license_type: 'it_agent')) }
    let(:workspace) { instance_double(::Workspace, id: 1, template_type: ::Workspace::TEMPLATE_TYPE[:it]) }
    let(:workspace_privilege) { ::WorkspacePrivilege.new }
    let(:account) { instance_double(::Account, id: 1) }

    before do
      allow(::Account).to receive(:current).and_return(account)
      allow(workspace_privilege).to receive(:workspace_role)
      allow(account).to receive(:journeys_enabled?).and_return(false)
    end

    it 'assigns IT supervisor role for ESM Cloud IT agents in IT template' do
      allow(account).to receive(:esm_cloud_type?).and_return(true)
      allow(workspace).to receive(:template_type).and_return(::Workspace::TEMPLATE_TYPE[:it])

      expect(workspace_privilege).to receive(:workspace_role).with(::Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME)

      workspace_privilege.send(:assign_workspace_manager_roles, workspace.id, user, ::Workspace::TEMPLATE_TYPE[:it])
    end

    it 'assigns B team supervisor role for ESM Cloud IT agents in non-IT template' do
      allow(account).to receive(:esm_cloud_type?).and_return(true)
      allow(workspace).to receive(:template_type).and_return(::Workspace::TEMPLATE_TYPE[:msp])

      expect(workspace_privilege).to receive(:workspace_role).with(::Itil::RolesConstants::B_TEAM_SUPERVISOR)

      workspace_privilege.send(:assign_workspace_manager_roles, workspace.id, user, ::Workspace::TEMPLATE_TYPE[:msp])
    end

    it 'assigns IT supervisor role for non-ESM Cloud IT agents' do
      allow(account).to receive(:esm_cloud_type?).and_return(false)
      allow(workspace).to receive(:template_type).and_return(::Workspace::TEMPLATE_TYPE[:msp])

      expect(workspace_privilege).to receive(:workspace_role).with(::Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME)

      workspace_privilege.send(:assign_workspace_manager_roles, workspace.id, user, ::Workspace::TEMPLATE_TYPE[:msp])
    end
  end

  describe 'freddy insights metrics' do
    let(:user) { double('User', id: 1, deleted?: false, helpdesk_agent?: true) }
    let(:workspace) { double('Workspace', id: 1) }
    let(:workspace_privilege) { WorkspacePrivilege.new }
    let(:role_changes) { { add: [{ id: 1, name: 'Account Admin', scope: 0, group_id: nil, workspace_id: nil, workspace_name: nil }] } }
    let(:logger) { double('Logger', info: nil, error: nil) }

    before do
      allow(Rails).to receive(:logger).and_return(logger)
      allow(NewRelic::Agent).to receive(:notice_error)
      allow(workspace_privilege).to receive(:user).and_return(user)
      allow(workspace_privilege).to receive(:workspace).and_return(workspace)
      allow(workspace_privilege).to receive(:user_id).and_return(user.id)
      allow(workspace_privilege).to receive(:account_id).and_return(1)
      allow(workspace_privilege).to receive(:save!).and_return(true)
      allow(workspace_privilege).to receive(:valid?).and_return(true)
      allow(workspace_privilege).to receive(:errors).and_return([])
      allow(user).to receive(:instance_variable_get).with(:@agent_role_changes).and_return(role_changes)
    end

    context 'when sending metrics' do
      describe '#send_freddy_insights_metrics' do
        it 'returns early when role_changes is blank' do
          allow(user).to receive(:instance_variable_get).with(:@agent_role_changes).and_return(nil)
          expect(SidekiqWorker).not_to receive(:enqueue)
          workspace_privilege.send(:send_freddy_insights_metrics)
        end

        it 'handles error in SidekiqWorker.enqueue' do
          error = StandardError.new('Test error')
          allow(SidekiqWorker).to receive(:enqueue).with(FreddyInsights::Handlers::UserRoleChangeHandler, { user_id: user.id, role_changes: role_changes }).and_raise(error)
          expect(logger).to receive(:error).with('Error enqueueing UserRoleChangeHandler: Test error')
          expect(NewRelic::Agent).to receive(:notice_error).with(error)
          workspace_privilege.send(:send_freddy_insights_metrics)
        end
      end
    end
  end
end
