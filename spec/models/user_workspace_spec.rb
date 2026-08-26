# frozen_string_literal: false
require 'spec_helper'

RSpec.describe User, type: :model do
  include RolesHelper
  include WorkspacesHelper

  before_all do
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[create_changes create_problems] )
    @agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
  end

  before do
    new_workspace
    add_agent_to_workspace(@agent, {privilege_list: [:create_changes]})
    add_agent_to_workspace(@agent, {privilege_list: privilege_list, workspace_display_id: new_workspace.display_id})
    clear_instance_variables
  end

  let_it_be(:privilege_list) { %w[create_changes create_problems] }
  let_it_be(:problem_privilege) { %w[create_problems] }
  let_it_be(:new_workspace) { create_workspace({template_type: :it}) }

  def clear_instance_variables
    @agent.instance_variable_set(:@user_workspaces_exclude_global, nil)
    @agent.instance_variable_set(:@user_workspaces, nil)
    @agent.instance_variable_set(:@privileged_workspaces_from_cache, nil)
  end

  describe '#user_workspaces_for_privileges' do
    it 'get the list of workspaces for privileges - create_changes, create_problems' do
      workspace_objects = @agent.user_workspaces_for_privileges(privilege_list)
      expect(workspace_objects.size).to eq(2)
      expect(workspace_objects).to include(primary_workspace, new_workspace)
    end

    it 'get the list of workspaces for privileges - create_problems' do
      workspace_objects = @agent.user_workspaces_for_privileges(problem_privilege)
      expect(workspace_objects.size).to eq(2)
      expect(workspace_objects).to include(new_workspace)
    end

    it 'get the list of workspaces including global workspace for privileges - create_changes, create_problems' do
      users_privileges_to_global_workspace(global_workspace)
      workspace_objects = @agent.user_workspaces_for_privileges(privilege_list, true)
      expect(workspace_objects.size).to eq(3)
      expect(workspace_objects).to include(global_workspace, primary_workspace, new_workspace)
    end

    it 'get the list of workspaces including global workspace for privileges - create_problems' do
      # if agent has privilege in global workspace they have privilege for entire workspaces
      users_privileges_to_global_workspace(global_workspace)
      workspace_objects = @agent.user_workspaces_for_privileges(problem_privilege, true)
      expect(workspace_objects.size).to eq(3)
      expect(workspace_objects).to include(global_workspace, primary_workspace, new_workspace)
    end
  end

  describe '#user_workspace_display_ids_for_privileges' do
    it 'get the list of workspaces display ids for privileges - create_changes, create_problems' do
      workspaces_display_ids = @agent.user_workspace_display_ids_for_privileges(privilege_list)
      expect(workspaces_display_ids.size).to eq(2)
      expect(workspaces_display_ids).to include(primary_workspace.display_id, new_workspace.display_id)
    end

    it 'get the list of workspaces display ids for privileges - create_problems' do
      workspaces_display_ids = @agent.user_workspace_display_ids_for_privileges(problem_privilege)
      expect(workspaces_display_ids.size).to eq(2)
      expect(workspaces_display_ids).to include(new_workspace.display_id)
    end

    it 'get the list of workspaces display ids including global workspace for privileges - create_changes, create_problems' do
      users_privileges_to_global_workspace(global_workspace)
      workspaces_display_ids = @agent.user_workspace_display_ids_for_privileges(privilege_list, true)
      expect(workspaces_display_ids.size).to eq(3)
      expect(workspaces_display_ids).to include(global_workspace.display_id, primary_workspace.display_id, new_workspace.display_id)
    end

    it 'get the list of workspaces display ids including global workspace for privileges - create_problems' do
      # if agent has privilege in global workspace they have privilege for entire workspaces
      users_privileges_to_global_workspace(global_workspace)
      workspaces_display_ids = @agent.user_workspace_display_ids_for_privileges(problem_privilege, true)
      expect(workspaces_display_ids.size).to eq(3)
      expect(workspaces_display_ids).to include(global_workspace.display_id, primary_workspace.display_id, new_workspace.display_id)
    end
  end

  describe '#user_accessible_workspace_for_privileges' do
    it 'get the workspace for privileges - create_changes, create_problems' do
      workspace = @agent.user_accessible_workspace_for_privileges(primary_workspace.display_id, privilege_list)
      expect(workspace).to eq(primary_workspace)
    end

    it 'get the global workspace for privileges - create_changes, create_problems' do
      users_privileges_to_global_workspace(global_workspace)
      workspace = @agent.user_accessible_workspace_for_privileges(global_workspace.display_id, privilege_list, true)
      expect(workspace).to eq(global_workspace)
    end
  end
end
