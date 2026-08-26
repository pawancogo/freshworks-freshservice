# frozen_string_literal: true
require 'spec_helper'

describe User do
  include GroupHelper
  include RolesHelper

  context 'workspace privileges' do
    before(:each) do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current

      @ws1 = @account.workspaces.create(
        name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
    end

    after(:each) do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current

    end

    it 'privileged_workspaces_groups_by_scope should give ws and groups by scope' do
      wg = create_group(@account, workspace_id: @ws1.display_id)

      view_role = create_role(privilege_list: ['view_contracts'])
      manage_role = create_role(privilege_list: ['manage_contracts'])
      delete_role = create_role(privilege_list: ['delete_contracts'])

      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{role_id: view_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [wg.id], roles:[{role_id: manage_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}]},
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{role_id: delete_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      user.make_current
      @user = user

      view_scp = user.privileged_workspaces_groups_by_scope('contract', :view_contracts)
      manage_scp = user.privileged_workspaces_groups_by_scope('contract', :manage_contracts) do |ws_priv, module_name, privilege|
        ws_priv.find_scope(module_name, true, privilege)
      end
      delete_scp = user.privileged_workspaces_groups_by_scope('contract', :delete_contracts)

      expect(view_scp.keys).to match_array([:all])
      expect(view_scp.dig(:all, :ws)).to match_array([@ws1.display_id])

      expect(manage_scp.keys).to match_array([:group])
      expect(manage_scp.dig(:group, :ws)).to match_array([@ws1.display_id])
      expect(manage_scp.dig(:group, :gp)).to match_array([0, wg.id])

      expect(delete_scp.keys).to match_array([:assigned])
      expect(delete_scp.dig(:assigned, :ws)).to match_array([@ws1.display_id])

      user.try(:destroy)
      RoleDeleteService.new({role_obj: view_role}).call
      RoleDeleteService.new({role_obj: manage_role}).call
      RoleDeleteService.new({role_obj: delete_role}).call
      wg.try(:destroy)
    end
  end
end
