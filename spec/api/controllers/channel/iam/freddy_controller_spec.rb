# frozen_string_literal: true
require 'spec_helper'
module Channel
  module Iam
    RSpec.describe FreddyController, type: :controller, v2_controller: true do
      before do
        setup
      end
      context 'when passing valid x-fid-authorization' do
      before do
        allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
      end
      it 'returns group id as response header' do
        current_user = @agent
        allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
        request.headers['x-fid-authorization'] = 'dummy'
        get :auth, format: :json
        expect(response.status).to(eq(200))
      end

      it 'returns only assigned group ids as response header' do
        current_user = @agent
        allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
        allow_any_instance_of(FreddyController).to receive(:all_group_access?).and_return(false)
        request.headers['x-fid-authorization'] = 'dummy'
        get :auth, format: :json
        expect(response.status).to(eq(200))
      end

      it 'returns only copilot in addon as response header' do
        current_user = @agent
        allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
        allow_any_instance_of(FreddyController).to receive(:all_group_access?).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:department_head, {options: {account_level_access: true}}).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:freddy_co_pilot).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:freddy_insights).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:ai_freddy_insights).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_account).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(true)
        request.headers['x-fid-authorization'] = 'dummy'
        get :auth, format: :json
        expect(response.headers['addons']).to eq('copilot')
      end

      it 'returns only insights in addon as response header with ai_freddy_insights privi' do
        current_user = @agent
        allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
        allow_any_instance_of(User).to receive(:privilege?).with(:department_head, {options: {account_level_access: true}}).and_return(true)
        allow_any_instance_of(FreddyController).to receive(:all_group_access?).and_return(false)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(::Account).to receive(:freddy_insights_feature?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:freddy_co_pilot).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:freddy_insights).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:ai_freddy_insights).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_account).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(true)
        request.headers['x-fid-authorization'] = 'dummy'
        get :auth, format: :json
        expect(response.headers['addons']).to eq('insights')
      end

      it 'returns only insights & copilot in addon as response header' do
        current_user = @agent
        allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
        allow_any_instance_of(User).to receive(:privilege?).with(:department_head, {options: {account_level_access: true}}).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(::Account).to receive(:freddy_insights_feature?).and_return(true)
        allow_any_instance_of(FreddyController).to receive(:all_group_access?).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:freddy_co_pilot).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:ai_freddy_insights).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_account).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(true)
        request.headers['x-fid-authorization'] = 'dummy'
        get :auth, format: :json
        expect(response.headers['addons']).to eq('copilot,insights')
      end

      it 'should not return response header with addon param when copilot feature not enabled' do
        current_user = @agent
        allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
        allow_any_instance_of(User).to receive(:privilege?).with(:department_head, {options: {account_level_access: true}}).and_return(true)
        allow_any_instance_of(FreddyController).to receive(:all_group_access?).and_return(false)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_account).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(true)
        request.headers['x-fid-authorization'] = 'dummy'
        get :auth, format: :json
        expect(response.headers['addons']).to eq(nil)
      end

      it 'should not return response header with addon param when copilot feature enabled and has no privilege' do
        current_user = @agent
        allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
        allow_any_instance_of(User).to receive(:privilege?).with(:department_head, {options: {account_level_access: true}}).and_return(true)
        allow_any_instance_of(FreddyController).to receive(:all_group_access?).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:freddy_co_pilot).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:ai_freddy_insights).and_return(false)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_account).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(true)
        request.headers['x-fid-authorization'] = 'dummy'
        get :auth, format: :json
        expect(response.headers['addons']).to be_empty
      end
    end

      context 'when unauthenticated (no credentials or session)' do
        before do
          allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
          allow(@account).to receive(:er_server_side_session_mgmt?).and_return(false)
          allow(controller).to receive(:current_user_session).and_return(nil)
          request.env['HTTP_AUTHORIZATION'] = nil
          request.env['x-fid-authorization'] = nil
          request.env.delete('HTTP_X_FID_AUTHORIZATION')
        end

        it 'returns 403 error response' do
          get :auth, format: :json
          expect(response.status).to(eq(403))
        end
      end

      context 'when passing x-fid-authorization and freddy insights are not enabled' do
        before do
          allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(false)
        end
        it 'returns 403 error response' do
          current_user = @agent
          allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
          request.headers['x-fid-authorization'] = 'dummy'
          get :auth, format: :json
          expect(response.status).to(eq(403))
        end
      end

      describe '#accessible_groups' do

        context 'when user has accross the workspace access but does not have view ticket privilege' do
          it 'should not return any group id from the workspace' do
            privileges_adv = double('PrivilegesAdv')
            privilege = :manage_tickets
            workspace_privilege = double('WorkspacePrivileges', privileges_adv: privileges_adv, workspace_id: 1)

            allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
            allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
            allow_any_instance_of(FreddyController).to receive(:token_payload).and_return({})
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
            allow_any_instance_of(User).to receive(:workspace_privileges).and_return(workspace_privilege)
            allow_any_instance_of(User).to receive(:workspace_ids).and_return([1])
            allow(workspace_privilege).to receive(:exclude_archived_ws).and_return(workspace_privilege)
            allow(workspace_privilege).to receive(:non_global).and_return([workspace_privilege])
            allow_any_instance_of(User).to receive(:unaccessible_group_ids_to_user).and_return([])
            allow(privileges_adv).to receive(:[]).with(:gl).and_return(1)
            allow(privileges_adv).to receive(:[]).with(:all_g).and_return(2)
            allow(privileges_adv).to receive(:[]).with(:spec_g).and_return(2)
            allow_any_instance_of(User).to receive(:has_access?).with(1, privilege).and_return(false)
            allow_any_instance_of(User).to receive(:has_access?).with(2, privilege).and_return(false)
            allow_any_instance_of(User).to receive(:has_access?).with(3, privilege).and_return(false)
            allow_any_instance_of(User).to receive(:privileged_groups).with(privilege, privileges_adv, 1).and_return([])

            request.headers['x-fid-authorization'] = 'dummy'
            get :auth, format: :json
            expect(response.headers['x-fw-auth-group-id']).to be_empty
            expect(response.headers['x-fw-auth-workspace-id']).to be_eql('1')
          end
        end

        context 'when user has accross the workspace access and has view ticket privilege' do
          it 'should return all group id from the workspace' do
            privileges_adv = double('PrivilegesAdv')
            privilege = :manage_tickets
            group_ids = double('GroupIds', map: [1])
            groups_from_cache = double('Groups', groups_from_cache: group_ids)
            workspace_privilege = double('WorkspacePrivileges', privileges_adv: privileges_adv, workspace_id: 1, workspace: groups_from_cache)

            allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
            allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
            allow_any_instance_of(User).to receive(:workspace_privileges).and_return(workspace_privilege)
            allow_any_instance_of(User).to receive(:workspace_ids).and_return([1])
            allow(workspace_privilege).to receive(:exclude_archived_ws).and_return(workspace_privilege)
            allow(workspace_privilege).to receive(:non_global).and_return([workspace_privilege])
            allow_any_instance_of(User).to receive(:unaccessible_group_ids_to_user).and_return([])
            allow(privileges_adv).to receive(:[]).with(:gl).and_return(1)
            allow_any_instance_of(User).to receive(:has_access?).with(1, privilege).and_return(true)
            allow_any_instance_of(User).to receive(:privileged_groups).with(privilege, privileges_adv, 1).and_return([])
            allow_any_instance_of(User).to receive(:privilege?).with(:manage_account).and_return(true)
            allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
            allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(true)

            request.headers['x-fid-authorization'] = 'dummy'
            get :auth, format: :json
            expect(response.headers['x-fw-auth-group-id']).not_to be_empty
            expect(response.headers['x-fw-auth-workspace-id']).to be_eql('1')
          end
        end

        context 'when user has member and observer group access and has view ticket privilege' do
          it 'should return member and group group ids from the workspace' do
            privileges_adv = double('PrivilegesAdv')
            privilege = :manage_tickets
            group_ids = double('GroupIds', map: [1])
            groups_from_cache = double('Groups', groups_from_cache: group_ids)
            workspace_privilege = double('WorkspacePrivileges', privileges_adv: privileges_adv, workspace_id: 1, workspace: groups_from_cache)
            workspace_agent_group_mapping = double('WorkspaceAgentGroupMapping', map: [3])

            allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
            allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
            allow_any_instance_of(User).to receive(:workspace_privileges).and_return(workspace_privilege)
            allow(workspace_privilege).to receive(:exclude_archived_ws).and_return(workspace_privilege)
            allow(workspace_privilege).to receive(:non_global).and_return([workspace_privilege])
            allow_any_instance_of(User).to receive(:unaccessible_group_ids_to_user).and_return([])
            allow_any_instance_of(User).to receive(:workspace_ids).and_return([1, 2])
            allow(privileges_adv).to receive(:[]).with(:gl).and_return(1)
            allow(privileges_adv).to receive(:[]).with(:all_g).and_return(2)
            allow(privileges_adv).to receive(:[]).with(:spec_g).and_return(3)
            allow_any_instance_of(User).to receive(:has_access?).with(1, privilege).and_return(false)
            allow_any_instance_of(User).to receive(:has_access?).with(2, privilege).and_return(true)
            allow_any_instance_of(User).to receive(:has_access?).with(3, privilege).and_return(false)
            allow_any_instance_of(User).to receive(:workspace_agent_group_mapping).and_return(workspace_agent_group_mapping)
            allow(workspace_agent_group_mapping).to receive(:[]).with(1).and_return(workspace_agent_group_mapping)
            allow_any_instance_of(User).to receive(:privileged_groups).with(privilege, privileges_adv, 1).and_return([])
            allow_any_instance_of(User).to receive(:privilege?).with(:manage_account).and_return(true)
            allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
            allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(true)

            request.headers['x-fid-authorization'] = 'dummy'
            get :auth, format: :json
            expect(response.headers['x-fw-auth-group-id']).to be_eql('3')
            expect(response.headers['x-fw-auth-workspace-id']).to be_eql('1,2')
          end
        end

        context 'when user has specific group access and has view ticket privilege' do
          it 'should return specific group ids from the workspace' do
            privileges_adv = double('PrivilegesAdv')
            privilege = :manage_tickets
            group_ids = double('GroupIds', map: [1])
            groups_from_cache = double('Groups', groups_from_cache: group_ids)
            workspace_privilege = double('WorkspacePrivileges', privileges_adv: privileges_adv, workspace_id: 1, workspace: groups_from_cache)
            privilege_groups_from_cache_esm = double('PrivilegeGroups', dig: [4])

            allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
            allow_any_instance_of(FreddyController).to receive(:fresh_id_authentication).and_return(current_user)
            allow_any_instance_of(FreddyController).to receive(:token_payload).and_return({})
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
            allow_any_instance_of(User).to receive(:workspace_privileges).and_return(workspace_privilege)
            allow_any_instance_of(User).to receive(:workspace_ids).and_return([1])
            allow(workspace_privilege).to receive(:exclude_archived_ws).and_return(workspace_privilege)
            allow(workspace_privilege).to receive(:non_global).and_return([workspace_privilege])
            allow_any_instance_of(User).to receive(:unaccessible_group_ids_to_user).and_return([])
            allow(privileges_adv).to receive(:[]).with(:gl).and_return(1)
            allow(privileges_adv).to receive(:[]).with(:all_g).and_return(2)
            allow(privileges_adv).to receive(:[]).with(:spec_g).and_return(3)
            allow_any_instance_of(User).to receive(:has_access?).with(1, privilege).and_return(false)
            allow_any_instance_of(User).to receive(:has_access?).with(2, privilege).and_return(false)
            allow_any_instance_of(User).to receive(:has_access?).with(3, privilege).and_return(true)
            allow_any_instance_of(User).to receive(:privilege_groups_from_cache_esm).and_return(privilege_groups_from_cache_esm)
            # allow(workspace_agent_group_mapping).to receive(:[]).with(1).and_return(workspace_agent_group_mapping)
            allow_any_instance_of(User).to receive(:privileged_groups).with(privilege, privileges_adv, 1).and_return([])

            request.headers['x-fid-authorization'] = 'dummy'
            get :auth, format: :json
            expect(response.headers['x-fw-auth-group-id']).to be_eql('4')
            expect(response.headers['x-fw-auth-workspace-id']).to be_eql('1')
          end
        end
      end
    end
  end
end
