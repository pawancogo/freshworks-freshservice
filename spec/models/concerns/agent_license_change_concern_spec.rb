# frozen_string_literal: true
require 'spec_helper'

describe ::AgentLicenseChangeConcern, type: :model do
  include WorkspaceHelper

  def ar_update_without_callbacks(object, attributes)
    object.update_columns(attributes)
  end

  context '#process_license_changes' do
    let(:agent) { FactoryBot.build_stubbed(:agent) }
    let(:user) { agent.user }
    let(:user_id) { agent.user_id }
    let(:workspace) { FactoryBot.build_stubbed(:workspace, restricted: false ) }
    let(:workspace_id) { workspace.id }
    let(:ws_privilege) do
      FactoryBot.build(:workspace_privilege, workspace_id: workspace_id, user_id: user_id, leader: true)
    end

    before do
      allow(ws_privilege).to receive(:workspace).and_return(workspace)
      allow(agent).to(receive(:sole_manager_in_workspace?).and_return(false))
    end

    context '#process_license_change_to_it' do

      before do
        allow(agent).to receive(:license_changed_to_it?).and_return(true)
      end

      it 'demotes a workspace manager' do
        agent.send(:process_license_change_to_it, ws_privilege)
        expect(ws_privilege.leader).to be(false)
      end

      it 'does not promote an agent workspace manager' do
        ws_privilege.leader = false
        agent.send(:process_license_change_to_it, ws_privilege)
        expect(ws_privilege.leader).to be(false)
      end

      it 'elevates only workspace manager in restricted workspace from business agent to it agent' do
        allow(agent).to receive(:sole_manager_in_workspace?).and_return(true)
        allow(ws_privilege).to receive(:it_supervisor_role).and_return(nil)
        workspace.restricted = true
        allow(ws_privilege).to receive(:convert_business_to_it_supervisor).and_return(nil)
        agent.send(:process_license_change_to_it, ws_privilege)
        expect(ws_privilege).to have_received(:convert_business_to_it_supervisor)
        expect(ws_privilege.leader).to be(true)
      ensure
        workspace.restricted = false
      end

      it 'elevates only workspace manager in restricted workspace even if agent has IT Supervisor role in workspace' do
        allow(agent).to receive(:sole_manager_in_workspace?).and_return(true)
        allow(ws_privilege).to receive(:it_supervisor_role).and_return(instance_double(Role))
        workspace.restricted = true
        allow(ws_privilege).to receive(:convert_business_to_it_supervisor).and_return(nil)
        agent.send(:process_license_change_to_it, ws_privilege)
        expect(ws_privilege).not_to have_received(:convert_business_to_it_supervisor)
        expect(ws_privilege.leader).to be(true)
      ensure
        workspace.restricted = false
      end

      it 'does not elevates only workspace manager in unrestricted workspace from business agent to it agent' do
        allow(agent).to receive(:sole_manager_in_workspace?).and_return(true)
        allow(ws_privilege).to receive(:convert_business_to_it_supervisor).and_return(nil)
        agent.send(:process_license_change_to_it, ws_privilege)
        expect(ws_privilege).not_to have_received(:convert_business_to_it_supervisor)
      end
    end

    context '#process_license_change_to_business' do
      before do
        allow(agent).to receive(:license_changed_to_it?).and_return(false)
        allow(agent).to receive(:license_changed_to_business?).and_return(true)
        workspace.template_type = Workspace::TEMPLATE_TYPE[:it]
      end

      it 'skips processing for restricted workspace sole manager' do
        workspace.restricted = true
        allow(ws_privilege).to receive(:sole_manager_in_ws?).and_return(true)
        expect(agent).not_to receive(:revoke_ws_admin_role)
        agent.send(:process_license_change_to_business, ws_privilege)
      ensure
        workspace.restricted = false
      end

      it 'skips processing for Business workspaces' do
        workspace.template_type = Workspace::TEMPLATE_TYPE[:hr]
        allow(ws_privilege).to receive(:restricted_ws_sole_manager?).and_return(false)
        expect(agent).not_to receive(:revoke_ws_admin_role)
        agent.send(:process_license_change_to_business, ws_privilege)
      end

      it 'skips processing for Global workspace' do
        workspace.template_type = Workspace::TEMPLATE_TYPE[:global]
        allow(ws_privilege).to receive(:restricted_ws_sole_manager?).and_return(false)
        expect(agent).not_to receive(:revoke_ws_admin_role)
        agent.send(:process_license_change_to_business, ws_privilege)
      end

      it 'revokes workspace admin role and demotes a manager' do
        allow(ws_privilege).to receive(:revoke_ws_admin_role).and_return(nil)
        allow(ws_privilege).to(receive(:sole_manager_in_ws?).and_return(true))
        agent.send(:process_license_change_to_business, ws_privilege)
        expect(ws_privilege).to have_received(:revoke_ws_admin_role)
        expect(ws_privilege.leader).to be(false)
      end
    end
  end

  context '#remove_account_wide_roles' do
    before_all do
      @user = FactoryBot.create(:user)
    end
    let(:user) { @user }
    let(:agent) { FactoryBot.build_stubbed(:agent, user: user, user_id: user.id) }

    let(:global_workspace) do
      FactoryBot.build_stubbed(:workspace, display_id: 1, template_type: Workspace::TEMPLATE_TYPE[:global])
    end
    let(:global_ws_id) { global_workspace.display_id }

    before do
      allow(Account.current).to receive(:global_workspace_from_cache).and_return(global_workspace)
    end

    it 'removes account-wide roles when global workspace exists' do
      user_role = RoleAssignmentService::Create.new({role_hash: {role_id: @account.roles.last.id, user_id: user.id, workspace_id: global_ws_id}, user_obj: user}).call
      expect { agent.send(:remove_account_wide_roles) }.to change { UserRole.exists?(user_role.id) }.from(true).to(false)
    end

    it 'does nothing when global workspace does not exist' do
      allow(Account.current).to receive(:global_workspace_from_cache).and_return(nil)
      expect { agent.send(:remove_account_wide_roles) }.not_to change { UserRole.count }
    end

    it 'does nothing when no account-wide roles exist' do
      expect { agent.send(:remove_account_wide_roles) }.not_to change { UserRole.count }
    end
  end

  context '#license_changed_to_it?' do
    before_all do
      @ws_agent = add_agent(@account, license_type: Agent.license_types[:business_agent]).agent
    end

    it 'returns true when license changed from business to it' do
      @ws_agent.update(license_type: Agent.license_types[:it_agent])
      expect(@ws_agent.license_changed_to_it?).to be(true)
    end

    it 'returns false when license did not change from business to it' do
      @ws_agent.update(points: 10)
      expect(@ws_agent.license_changed_to_it?).to be(false)
    end

    it 'returns false when license changed from it to business' do
      ar_update_without_callbacks(@ws_agent, { license_type: Agent.license_types[:it_agent] })
      @ws_agent.update(license_type: Agent.license_types[:business_agent])
      expect(@ws_agent.license_changed_to_it?).to be(false)
    end
  end

  context 'when agent license type update' do

    before_all do
      @previous_workspace = Workspace.current
      @agent_workspace = create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it])
    end

    before do
      @agent_workspace.update(restricted: false)
      @agent_workspace.make_current
    end

    after(:all) do
      @previous_workspace.make_current
      @previous_workspace = nil
    end

    def agent_with_manager_roles(agent_type)
      user_role_attributes = ws_manager_roles(agent_type).map do |role_name|
        role = @account.roles.find_by(name: role_name)
        { role_id: role.id, workspace_id: @agent_workspace.display_id }
      end
      agent_options = {
        user_roles_attributes: user_role_attributes,
        license_type: Agent.license_types[agent_type],
        ws_leader_of: [ @agent_workspace.display_id ]
      }
      new_user = add_agent(@account, agent_options)
      new_user.agent
    end

    def ws_manager_roles(agent_type)
      Agent::WORKSPACE_MANAGER_DEFAULT_ROLES[agent_type]
    end

    def ws_privilege
      WorkspacePrivilege.find_by(user_id: ws_agent.user_id, workspace_id: @agent_workspace.display_id)
    end

    def agent_roles_in_workspace
      ws_agent.user.user_roles.includes(:role).where(workspace_id: @agent_workspace.display_id)
              .map { |user_role| user_role.role.name }.uniq
    end

    context 'from business to it' do
      before_all do
        # @agent_workspace = create_workspaces
        @business_agent_with_manager_roles = agent_with_manager_roles(:business_agent)
      end

      let(:ws_agent) { @business_agent_with_manager_roles }

      before do
        ar_update_without_callbacks(ws_agent, { license_type: Agent.license_types[:business_agent] })
        ar_update_without_callbacks(ws_privilege, { leader: true })
      end

      it 'promotes a workspace manager to IT roles when only leader of restricted ws' do
        @agent_workspace.update(restricted: true)
        ws_agent.update(license_type: Agent.license_types[:it_agent])
        current_assigned_roles = agent_roles_in_workspace
        aggregate_failures do
          expect(current_assigned_roles).not_to include(Itil::RolesConstants::B_TEAM_SUPERVISOR)
          expect(current_assigned_roles).to include(*ws_manager_roles(:it_agent))
          expect(ws_privilege.manager?).to be(true)
        end
      end

      it 'demotes a workspace manager in unrestricted ws without changing roles' do
        ws_agent.update(license_type: Agent.license_types[:it_agent])
        aggregate_failures do
          expect(agent_roles_in_workspace).to include(Itil::RolesConstants::B_TEAM_SUPERVISOR)
          expect(agent_roles_in_workspace).to include(*ws_manager_roles(:business_agent))
          expect(ws_privilege.manager?).to be(false)
        end
      end
    end

    context 'from it to business' do
      before_all do
        @it_agent_with_manager_roles = agent_with_manager_roles(:it_agent)
      end

      let(:ws_agent) { @it_agent_with_manager_roles }

      before do
        ar_update_without_callbacks(ws_agent, { license_type: Agent.license_types[:it_agent] })
        ar_update_without_callbacks(ws_privilege, { leader: true })
      end

      it 'skips processing for restricted ws sole managers' do
        @agent_workspace.update(restricted: true)
        ws_agent.update(license_type: Agent.license_types[:business_agent])
        current_assigned_roles = agent_roles_in_workspace
        aggregate_failures do
          expect(current_assigned_roles).to include(Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME)
          expect(current_assigned_roles).to include(Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME)
          expect(ws_privilege.manager?).to be(true)
        end
      end

      it 'demotes a workspace manager in unrestricted ws and removes admin role' do
        ws_agent.update(license_type: Agent.license_types[:business_agent])
        current_assigned_roles = agent_roles_in_workspace
        aggregate_failures do
          expect(current_assigned_roles).to include(Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME)
          expect(current_assigned_roles).not_to include(Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME)
          expect(ws_privilege.manager?).to be(false)
        end
      end
    end
  end
end
