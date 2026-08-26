# frozen_string_literal: true

module Solution
  class FolderVisibilityScope
    def initialize(user:, portal: nil)
      @user = user
      @account = Account.current
      @portal = portal
    end

    def call
      folders_and_descendants
    end

    private

    def visible_folders
      @_visible_folders ||= begin
        case
        when !@user
          scope = scoper.where(visibility: all_user_scopes)
          scope.from_accessible_workspaces if scope.present?
        when @user.agent? && @user.can_view_all_solutions?
          scoper
        when @user.agent?
          WorkspaceStrategies::Helpers::Solution.fetch(:agent_folder_visibility_scope, agent_scope, agent_workspace_visibility_scope, agents_in_workspace_visibility_scope, client_applicability_scope, agent_groups_visibility_scope)
        when @user.customer?
          WorkspaceStrategies::Helpers::Solution.fetch(:customer_folder_visibility_scope, requester_scope, client_applicability_scope, requester_groups_visibility_scope, department_visibility_scope)
        else
          Solution::Folder.none
        end
      end
    end

    def scoper
      root_folders_scoper = @account.folders.roots
      @account.multiple_portals_itsm_enabled? ? root_folders_scoper.accessible_in_portal(@portal) : root_folders_scoper
    end

    def all_user_scopes
      Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:anyone]
    end

    def agent_scope
      scoper.where(visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN.fetch_values(:anyone, :logged_users, :agents, :departments, :requester_groups))
    end

    def requester_scope
      scoper.where(visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN.fetch_values(:anyone, :logged_users))
    end

    def agents_in_workspace_visibility_scope
      scope = scoper.where(visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces], id: @user.workspace_visible_folders)
      scope = scope.from_accessible_workspaces
      scope
    end

    def agent_groups_visibility_scope
      scoper.where(visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups], id: @user.fetch_groups_folders)
    end

    def department_visibility_scope
      scoper.where(visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:departments], id: @user.fetch_user_department_folders)
    end

    def requester_groups_visibility_scope
      scoper.where(visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:requester_groups], id: @user.fetch_requester_groups_folders)
    end

    def agent_workspace_visibility_scope
      if !@user.can_manage_solutions?
        user_workspace_ids = WorkspaceStrategies::Helpers::Solution.fetch(:accessible_workspace_ids)
        scoper.where(workspace_id: user_workspace_ids)
      else
        scoper
      end
    end

    def client_applicability_scope
      scoper.where(id: @user.client_accessible_folder_ids)
    end

    def folders_and_descendants
      @account.solution_folder_hierarchy_allowed? ? visible_folders.or(descendants) : visible_folders
    end

    def descendants
      @account.folders.where(id: Solution::Folder.with_roots(visible_folders).ids)
    end
  end
end
