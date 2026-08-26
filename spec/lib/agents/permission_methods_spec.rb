# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Agents::PermissionMethods, type: :helper do
  include RolesHelper
  include WorkspacesHelper

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
  end

  before_all do
    @user = add_test_agent(@account)

    @new_workspace = create_workspace
    @primary_ws = @account.workspaces.primary_workspace
    @t_role = create_role(privilege_list: %w[manage_tickets view_tickets])
    @tcpr_role = create_role(privilege_list: %w[manage_tickets view_changes manage_changes view_releases manage_releases view_problems manage_problems])
    add_agent_to_workspace(@user, {privilege_list: [:view_solutions]})
    add_agent_to_workspace(@user, {privilege_list: [:view_solutions], workspace_display_id: @new_workspace.display_id})
  end

  after(:all) do

    User.reset_current_user
  end

  context 'Agent for solution article' do
    it 'should have view permission' do
      # to return true
      allow_any_instance_of(Agents::PermissionMethods).to receive(:all_solutions_permission).and_return(true)
      view_perm = @user.agent.all_solutions_permission
      expect(view_perm).to eq(true)
      # to return false
      allow_any_instance_of(Agents::PermissionMethods).to receive(:all_solutions_permission).and_return(false)
      publish_perm = @user.agent.all_solutions_permission(:publish_solution)
      expect(publish_perm).to eq(false)
    end
  end

  describe '#all_solutions_in_atleast_one_worspace' do
    context 'when agent has all solutions privilege in atleast one workspace' do
      it 'returns true' do

        view_perm = @user.agent.all_solutions_in_atleast_one_workspace
        expect(view_perm).to eq(true)
      end
    end
    context 'when agent does not have all solutions privilege in any workspaces' do
      it 'returns false' do

        allow_any_instance_of(WorkspacePrivilege).to receive(:all_solutions_in_atleast_one_workspace).and_return(false)
        publish_perm = @user.agent.all_solutions_in_atleast_one_workspace(:publish_solution)
        expect(publish_perm).to eq(false)
      end
    end
  end

  describe '#group_solutions_permission' do
    context 'when agent has group solutions privilege in atleast one workspace' do
      it 'returns true' do

        allow_any_instance_of(WorkspacePrivilege).to receive(:group_solutions_permission).and_return(true)
        view_perm = @user.agent.group_solutions_permission
        expect(view_perm).to eq(true)
      end
    end
    context 'when agent does not have group solutions privilege in any workspaces' do
      it 'returns false' do

        allow_any_instance_of(WorkspacePrivilege).to receive(:group_solutions_permission).and_return(false)
        publish_perm = @user.agent.group_solutions_permission(:publish_solution)
        expect(publish_perm).to eq(false)
      end
    end

    context 'when workspace privilege does not have group solutions privilege' do
      it 'returns false' do

        view_perm = @user.workspace_privileges.last.group_solutions_permission
        expect(view_perm).to eq(false)
      end
    end
  end

  describe '#assigned_solutions_permission' do
    context 'when agent has assigned solutions privilege in atleast one workspace' do
      it 'returns true' do

        allow_any_instance_of(WorkspacePrivilege).to receive(:assigned_solutions_permission).and_return(true)
        view_perm = @user.agent.assigned_solutions_permission
        expect(view_perm).to eq(true)
      end
    end
    context 'when agent does not have assigned solutions privilege in any workspaces' do
      it 'returns false' do

        allow_any_instance_of(WorkspacePrivilege).to receive(:assigned_solutions_permission).and_return(false)
        publish_perm = @user.agent.assigned_solutions_permission(:publish_solution)
        expect(publish_perm).to eq(false)
      end
    end

    context 'when workspace privilege does not have assigned solutions privilege' do
      it 'returns false' do

        view_perm = @user.workspace_privileges.last.assigned_solutions_permission
        expect(view_perm).to eq(false)
      end
    end
  end

  context 'Agent with TCPR in workspaces' do
    it 'should have permission to all modules without business ws restriction flag' do

      test_user = add_test_esm_agent(@account, ws_info(@tcpr_role))
      perm = test_user.all_module_permission
      expect(perm).to eq(true)
    end

    it 'should have permission to all modules without business ws restriction flag' do

      test_user = add_test_esm_agent(@account, ws_info(@t_role))
      perm = test_user.all_module_permission
      expect(perm).to eq(true)
    end
  end

  describe 'workspace privilege method calls' do
    context 'matching_scopes_adv method' do
      it 'should return workspace privilege hash' do
        match_scope_adv = @user.workspace_privileges.last.matching_scopes_adv
        expect(match_scope_adv.keys).to include(*CommonConstants::ALL_SCOPE_MODULES)
        expect(match_scope_adv.keys).to include(*CommonConstants::WORKSPACE_SCOPE_PRIVILEGE_MAPPING.keys)
      end

      it 'should return workspace privilege hash with specific modules' do
        module_names = [:ticket]
        match_scope_adv = @user.workspace_privileges.last.matching_scopes_adv(modules: module_names)
        expect(match_scope_adv.keys).to include(*module_names)
        expect(match_scope_adv.keys).not_to include(*CommonConstants::WORKSPACE_SCOPE_PRIVILEGE_MAPPING.keys)
      end

      it 'should return not workspace privilege hash' do
        allow(helper).to receive(:is_a?).with(WorkspacePrivilege).and_return(false)
        allow(helper).to receive(:find_scope).with(anything).and_return(:all)
        match_scope_adv = helper.matching_scopes_adv
        expect(match_scope_adv.keys).to include(*CommonConstants::ALL_SCOPE_MODULES)
      end

      it 'should add journey_request_activity with same scope as journey_request when flag is enabled' do
        # Create a user with journey_request privileges
        journey_role = create_role(privilege_list: %w[view_journey_requests manage_journey_requests])
        test_user = add_test_esm_agent(@account, { workspace_info: [
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: journey_role.id }] }
        ]})

        workspace_priv = test_user.workspace_privileges.first
        match_scope_adv = workspace_priv.matching_scopes_adv

        # Verify both journey_request and journey_request_activity exist
        expect(match_scope_adv.keys).to include(:journey_request)
        expect(match_scope_adv.keys).to include(:journey_request_activity)

        # Verify journey_request_activity has the same scope as journey_request
        expect(match_scope_adv[:journey_request_activity]).to eq(match_scope_adv[:journey_request])
      end
    end
  end

  describe "#add_scopes_for_module with :itam_modules" do
    let(:adv_scopes) { {} }
    let(:itam_modules) { [:device, :os, :software_component, :resource] }

    before do
      allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
    end

    context 'when asset scope is nil' do
      it 'sets nil scope and groups for all itam modules' do
        allow(helper).to receive(:find_scope).with(:asset).and_return(nil)
        helper.add_scopes_for_module(:itam_modules, adv_scopes)

        itam_modules.each do |mod|
          expect(adv_scopes[mod]).to eq({ scope: nil, groups: nil })
        end
      end
    end

    context 'when asset scope is :all' do
      it 'sets translated global scope and nil groups for all itam modules' do
        allow(helper).to receive(:find_scope).with(:asset).and_return(:all)
        allow(I18n).to receive(:t).with(Agents::PermissionMethods::SCOPE_TEXT[:all], locale: :en).and_return('Global')

        helper.add_scopes_for_module(:itam_modules, adv_scopes)

        itam_modules.each do |mod|
          expect(adv_scopes[mod]).to eq({ scope: 'Global', groups: nil })
        end
      end
    end

    context 'when asset scope is :spec_group' do
      it 'sets translated scope and computed groups for all itam modules' do
        allow(helper).to receive(:find_scope).with(:asset).and_return(:spec_group)
        allow(I18n).to receive(:t).with(Agents::PermissionMethods::SCOPE_TEXT[:spec_group], locale: :en).and_return('Specific Group')

        user_double = instance_double('User')
        allow(helper).to receive(:user).and_return(user_double)
        allow(helper).to receive(:privileges_adv).and_return(:irrelevant)
        allow(helper).to receive(:workspace_id).and_return(123)
        allow(user_double).to receive(:privileged_groups).and_return([:grp1, :grp2])

        helper.add_scopes_for_module(:itam_modules, adv_scopes)

        itam_modules.each do |mod|
          expect(adv_scopes[mod]).to eq({ scope: 'Specific Group', groups: [:grp1, :grp2] })
        end
      end
    end

    context 'when the itam_powered_from_device42 is disabled' do
      it 'does not add any itam modules' do
        allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
        helper.add_scopes_for_module(:itam_modules, adv_scopes)
        expect(adv_scopes.keys & itam_modules).to be_empty
      end
    end
  end

  private

  def ws_info(ticket_role)
    { workspace_info:
      [
        { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: @tcpr_role.id }] },
        { workspace_id: @new_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: ticket_role.id }] }
      ]
      }
  end
end
