# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspacePrivilege, type: :model do
  include WorkspaceHelper
  include UsersHelper
  include RolesHelper

  describe '#build_and_assign_workspace_roles' do
    before_all do
      @agent_workspace = create_workspaces
      @test_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: @agent_workspace.display_id, observer_of: [], member_of: [], roles: [] }])
    end

    context 'when Journey Request Supervisor ERM flag is enabled' do
      before do
        @journey_supervisor_role = create_role(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR, privilege_list: ['view_journeys'])
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      end

      it 'includes Journey Request Supervisor role in role list' do
        workspace_privilege = described_class.new

        expect(workspace_privilege).to receive(:update_scopes_to_be_global) do |user, role_ids|
          expect(user).to eq(@test_agent)
          expect(role_ids).to include(@journey_supervisor_role.id)
        end
        expect(workspace_privilege).to receive(:create_non_existing_roles)

        workspace_privilege.send(:build_and_assign_workspace_roles, @test_agent, [], @agent_workspace.display_id)
      end

      it 'adds Journey Request Supervisor role to existing roles' do
        workspace_privilege = described_class.new
        other_role = create_role(name: 'Test Role', privilege_list: ['view_tickets'])

        expect(workspace_privilege).to receive(:update_scopes_to_be_global) do |_, role_ids|
          expect(role_ids).to include(other_role.id)
          expect(role_ids).to include(@journey_supervisor_role.id)
          expect(role_ids.size).to eq(2)
        end
        expect(workspace_privilege).to receive(:create_non_existing_roles)

        workspace_privilege.send(:build_and_assign_workspace_roles, @test_agent, [other_role.id], @agent_workspace.display_id)
      end

      it 'executes successfully without errors' do
        workspace_privilege = described_class.new

        allow(workspace_privilege).to receive(:update_scopes_to_be_global)
        allow(workspace_privilege).to receive(:create_non_existing_roles)

        expect do
          workspace_privilege.send(:build_and_assign_workspace_roles, @test_agent, [], @agent_workspace.display_id)
        end.not_to raise_error

        expect(workspace_privilege).to have_received(:update_scopes_to_be_global)
        expect(workspace_privilege).to have_received(:create_non_existing_roles)
      end

      it 'covers Journey Request Supervisor role conditional logic' do
        workspace_privilege = described_class.new
        captured_role_ids = nil

        expect(workspace_privilege).to receive(:update_scopes_to_be_global) do |_, role_ids|
          captured_role_ids = role_ids.dup
        end
        expect(workspace_privilege).to receive(:create_non_existing_roles)

        workspace_privilege.send(:build_and_assign_workspace_roles, @test_agent, [], @agent_workspace.display_id)

        expect(captured_role_ids).to include(@journey_supervisor_role.id)
      end

      it 'handles gracefully when Journey Request Supervisor role does not exist' do
        # Mock Role.find_by to return nil to explicitly test safe navigation (&.)
        allow(Role).to receive(:find_by).with(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR).and_return(nil)

        workspace_privilege = described_class.new

        # When no roles exist, the method should return early without calling these methods
        expect(workspace_privilege).not_to receive(:update_scopes_to_be_global)
        expect(workspace_privilege).not_to receive(:create_non_existing_roles)

        # Should not crash when role is nil - tests safe navigation (&.)
        expect do
          workspace_privilege.send(:build_and_assign_workspace_roles, @test_agent, [], @agent_workspace.display_id)
        end.not_to raise_error
      end

      it 'handles gracefully when journeys feature is disabled' do
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)

        workspace_privilege = described_class.new

        # When journeys feature is disabled, the method should return early without calling these methods
        expect(workspace_privilege).not_to receive(:update_scopes_to_be_global)
        expect(workspace_privilege).not_to receive(:create_non_existing_roles)

        workspace_privilege.send(:build_and_assign_workspace_roles, @test_agent, [], @agent_workspace.display_id)
      end

      it 'handles gracefully when Journey Request Supervisor role does not exist AND journeys feature is disabled' do
        # Mock Role.find_by to return nil to explicitly test safe navigation (&.)
        allow(Role).to receive(:find_by).with(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR).and_return(nil)
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)

        workspace_privilege = described_class.new

        # When both role is nil AND journeys disabled, method should return early
        expect(workspace_privilege).not_to receive(:update_scopes_to_be_global)
        expect(workspace_privilege).not_to receive(:create_non_existing_roles)

        expect do
          workspace_privilege.send(:build_and_assign_workspace_roles, @test_agent, [], @agent_workspace.display_id)
        end.not_to raise_error
      end
    end

    context 'when Journey Request Supervisor ERM flag is disabled (old logic)' do
      before do
        @journey_owner_role = create_role(name: 'Journey Request Owner', privilege_list: ['view_journeys'])
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      end

      it 'does not include Journey Request Owner when journeys disabled' do
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)
        workspace_privilege = described_class.new

        # When journeys is disabled and no roles are passed, method returns early
        expect(workspace_privilege).not_to receive(:update_scopes_to_be_global)
        expect(workspace_privilege).not_to receive(:create_non_existing_roles)

        workspace_privilege.send(:build_and_assign_workspace_roles, @test_agent, [], @agent_workspace.display_id)
      end

      it 'handles gracefully when journeys feature is disabled (old logic)' do
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)

        workspace_privilege = described_class.new

        # When journeys feature is disabled, the method should return early without calling these methods
        expect(workspace_privilege).not_to receive(:update_scopes_to_be_global)
        expect(workspace_privilege).not_to receive(:create_non_existing_roles)

        workspace_privilege.send(:build_and_assign_workspace_roles, @test_agent, [], @agent_workspace.display_id)
      end
    end
  end

  describe '#assign_feature_based_roles' do
    let(:workspace_privilege) { described_class.new }
    let(:test_user) { @account.users.first.agent }
    let(:test_workspace_id) { Workspace.primary_workspace.display_id }
    let(:journey_owner_role) { create_role(name: 'Journey Request Owner', privilege_list: ['view_journeys']) }

    before do
      allow(Account).to receive(:current).and_return(@account)
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Early return when journeys feature is disabled (line 441)
    # Impact: Authorization and permission logic
    context 'when journeys feature is disabled' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)
      end

      it 'returns early without processing further' do
        expect(Role).not_to receive(:find_by)
        expect(workspace_privilege).not_to receive(:create_non_existing_roles)

        workspace_privilege.assign_feature_based_roles(test_workspace_id, test_user)
      end

      it 'does not raise any errors' do
        expect do
          workspace_privilege.assign_feature_based_roles(test_workspace_id, test_user)
        end.not_to raise_error
      end
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Early return when Journey Request Owner role is blank/nil (line 443)
    # Impact: Authorization and permission logic
    context 'when Journey Request Owner role does not exist' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
        allow(Role).to receive(:find_by).with(name: 'Journey Request Owner').and_return(nil)
      end

      it 'returns early without creating roles' do
        expect(workspace_privilege).not_to receive(:create_non_existing_roles)

        workspace_privilege.assign_feature_based_roles(test_workspace_id, test_user)
      end

      it 'does not raise any errors' do
        expect do
          workspace_privilege.assign_feature_based_roles(test_workspace_id, test_user)
        end.not_to raise_error
      end
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Successfully proceeds to role creation when conditions are met
    # Impact: Core business functionality
    context 'when journeys enabled and role exists' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
        journey_owner_role # create the role
      end

      it 'proceeds to create_non_existing_roles with correct parameters' do
        expected_roles = [
          {
            role_id: journey_owner_role.id,
            scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'],
            group_id: nil,
            workspace_id: test_workspace_id
          }
        ]

        expect(workspace_privilege).to receive(:create_non_existing_roles)
          .with(test_user, [journey_owner_role.id], expected_roles)

        workspace_privilege.assign_feature_based_roles(test_workspace_id, test_user)
      end
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Both conditions fail (journeys disabled AND role blank)
    # Impact: Authorization and permission logic
    context 'when journeys disabled and role does not exist' do
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)
        allow(Role).to receive(:find_by).with(name: 'Journey Request Owner').and_return(nil)
      end

      it 'returns early at first condition without checking role existence' do
        expect(Role).not_to receive(:find_by)
        expect(workspace_privilege).not_to receive(:create_non_existing_roles)

        workspace_privilege.assign_feature_based_roles(test_workspace_id, test_user)
      end
    end
    context 'when freddy copilot addon is enabled' do
      let(:copilot_role) { create_role(name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME, default: true) }

      before do
        allow(Account.current).to receive(:freddy_copilot_addon?).and_return(true)
        allow(Account.current).to receive_message_chain(:roles, :find_by)
                                    .with(default: true, name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME)
                                    .and_return(copilot_role)
      end

      it 'adds copilot role to roles_to_assign' do
        expected_roles = [
          {
            role_id: copilot_role.id,
            scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'],
            group_id: nil,
            workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
          }
        ]

        expect(workspace_privilege).to receive(:create_non_existing_roles)
                                         .with(test_user, [copilot_role.id], expected_roles)

        workspace_privilege.assign_feature_based_roles(test_workspace_id, test_user)
      end
    end

    context 'when copilot addon enabled but role missing' do
      before do
        allow(Account.current).to receive(:freddy_copilot_addon?).and_return(true)
        allow(Account.current).to receive_message_chain(:roles, :find_by).and_return(nil)
      end

      it 'returns early without creating roles' do
        expect(workspace_privilege).not_to receive(:create_non_existing_roles)
        workspace_privilege.assign_feature_based_roles(test_workspace_id, test_user)
      end
    end

    context 'when both journeys and copilot addons are enabled' do
      let(:copilot_role) { create_role(name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME, default: true) }
      before do
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
        allow(Account.current).to receive(:freddy_copilot_addon?).and_return(true)
        journey_owner_role
        allow(Account.current).to receive_message_chain(:roles, :find_by)
                                    .and_return(copilot_role)
      end

      it 'creates roles for both features' do
        expect(workspace_privilege).to receive(:create_non_existing_roles) do |_user, role_ids, roles|
          expect(role_ids).to contain_exactly(journey_owner_role.id, copilot_role.id)
          expect(roles.size).to eq(2)
        end
        workspace_privilege.assign_feature_based_roles(test_workspace_id, test_user)
      end
    end
  end

  describe '#update_scopes_to_be_global' do
    before_all do
      @test_workspace = create_workspaces({ name: "Test WS #{Time.zone.now}" })
      @test_role = create_role(name: "Test Role #{Time.zone.now}", privilege_list: ['view_tickets'])
      @test_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: @test_workspace.display_id, observer_of: [], member_of: [], roles: [] }])
    end
    context 'when user has non-global scoped roles' do
      let!(:non_global_user_role) do
        role_hash = {
          user_id: @test_agent.id,
          role_id: @test_role.id,
          workspace_id: @test_workspace.display_id,
          scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], # Non-global scope
          account_id: @account.id
        }
        RoleAssignmentService::Create.new(role_hash: role_hash, user_obj: @test_agent).call
      end

      it 'updates non-global roles to have global scope' do
        allow(Account).to receive(:current).and_return(@account)
        # Expect RoleAssignmentService::Update to be called with correct parameters
        expect(RoleAssignmentService::Update).to receive(:new).with(
          user_role_obj: non_global_user_role,
          user_role_params: { scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
        ).and_call_original
        @test_agent.workspace_privileges.last.send(:update_scopes_to_be_global, @test_agent, [@test_role.id])
        expect(@test_agent.user_roles.last.scope).to eq(User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'])
      end
    end
  end

  describe '#clear_user_workspace_association_entities' do
    include GroupHelper

    before do
      allow(Account).to receive(:current).and_return(@account)
    end

    before_all do
      @ws_agent_groups_workspace = create_workspaces
      @ws_other_non_global = create_workspaces
    end

    context 'when the user still has at least one other non-global workspace privilege' do
      let(:group) { create_group(@account, name: "ws_priv_ag_retain_#{Time.now.to_i}") }
      let(:user) do
        add_test_esm_agent(@account, workspace_info: [
          { workspace_id: @ws_agent_groups_workspace.display_id, observer_of: [], member_of: [], roles: [] },
          { workspace_id: @ws_other_non_global.display_id, observer_of: [], member_of: [], roles: [] }
        ])
      end
      let!(:agent_group) do
        user.agent_groups.create!(
          account_id: @account.id,
          workspace_id: @ws_agent_groups_workspace.display_id,
          group_id: group.id
        )
      end

      it 'does not destroy agent_groups for the workspace being removed' do
        privilege = user.workspace_privileges.find_by!(workspace_id: @ws_agent_groups_workspace.display_id)
        expect(privilege).not_to receive(:remove_agent_group_mapping)
        privilege.destroy
        expect(AgentGroup.exists?(agent_group.id)).to be(true)
        expect(user.reload.agent_groups.where(workspace_id: @ws_agent_groups_workspace.display_id).count).to eq(1)
      end
    end

    context 'when the user has no remaining non-global workspace privileges after destroy' do
      let(:group) { create_group(@account, name: "ws_priv_ag_clear_#{Time.now.to_i}") }
      let(:user) do
        add_test_esm_agent(@account, workspace_info: [
          { workspace_id: @ws_agent_groups_workspace.display_id, observer_of: [], member_of: [], roles: [] }
        ])
      end
      let!(:agent_group) do
        user.agent_groups.create!(
          account_id: @account.id,
          workspace_id: @ws_agent_groups_workspace.display_id,
          group_id: group.id
        )
      end

      it 'destroys agent_groups for that workspace' do
        privilege = user.workspace_privileges.find_by!(workspace_id: @ws_agent_groups_workspace.display_id)
        privilege.destroy
        expect(AgentGroup.exists?(agent_group.id)).to be(false)
        expect(AgentGroup.where(id: agent_group.id)).to be_empty
      end

      it 'invokes remove_agent_group_mapping when product group sync is enabled' do
        privilege = user.workspace_privileges.find_by!(workspace_id: @ws_agent_groups_workspace.display_id)
        allow(privilege).to receive(:product_group_sync_enabled?).and_return(true)
        expect(privilege).to receive(:remove_agent_group_mapping).with([group.id.to_s])
        privilege.destroy
      end
    end

    context 'when user loses non-global workspaces in sequence (A then B)' do
      let(:group_a) { create_group(@account, name: "ws_priv_seq_a_#{Time.now.to_i}") }
      let(:group_b) { create_group(@account, name: "ws_priv_seq_b_#{Time.now.to_i}") }
      let(:user) do
        add_test_esm_agent(@account, workspace_info: [
          { workspace_id: @ws_agent_groups_workspace.display_id, observer_of: [], member_of: [], roles: [] },
          { workspace_id: @ws_other_non_global.display_id, observer_of: [], member_of: [], roles: [] }
        ])
      end
      let!(:agent_group_a) do
        user.agent_groups.create!(
          account_id: @account.id,
          workspace_id: @ws_agent_groups_workspace.display_id,
          group_id: group_a.id
        )
      end
      let!(:agent_group_b) do
        user.agent_groups.create!(
          account_id: @account.id,
          workspace_id: @ws_other_non_global.display_id,
          group_id: group_b.id
        )
      end

      it 'retains agent_groups on first unmap when another non-global workspace remains, then clears all on last unmap and syncs FreshID' do
        privilege_a = user.workspace_privileges.find_by!(workspace_id: @ws_agent_groups_workspace.display_id)
        privilege_b = user.workspace_privileges.find_by!(workspace_id: @ws_other_non_global.display_id)

        expect(privilege_a).not_to receive(:remove_agent_group_mapping)
        privilege_a.destroy

        expect(AgentGroup.exists?(agent_group_a.id)).to be(true)
        expect(AgentGroup.exists?(agent_group_b.id)).to be(true)

        allow(privilege_b).to receive(:product_group_sync_enabled?).and_return(true)
        expect(privilege_b).to receive(:remove_agent_group_mapping).with(match_array([group_a.id.to_s, group_b.id.to_s]))
        privilege_b.destroy

        expect(AgentGroup.exists?(agent_group_a.id)).to be(false)
        expect(AgentGroup.exists?(agent_group_b.id)).to be(false)
      end
    end
  end
end
