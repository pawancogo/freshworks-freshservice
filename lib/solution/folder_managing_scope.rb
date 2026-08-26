# frozen_string_literal: true

module Solution
  class FolderManagingScope
    def initialize(context:, privilege: nil, include_deleted: false)
      @privilege = privilege
      @context = context # account/category
      @include_deleted = include_deleted
      @user = User.current
      @account = Account.current
    end

    def call
      folders_and_descendants
    end

    private

    def account_folders
      @account_folders ||= @include_deleted ? @account.folders.with_deleted : @account.folders
    end

    def all_managing_folders
      # we are fetching all the root folder's only
      WorkspaceStrategies::Helpers::Solution.fetch(:folder_managing_scope, group_access_scopes, no_access_scopes, client_access_scopes, no_group_access_scopes)
    end

    def parent_scoper
      @parent_scoper ||= account_folders.where(id: all_managing_folders)
    end

    def groups
      @privilege ? @user.privileged_groups(@privilege) : @user.agent_groups.map(&:group_id)
    end

    def folders
      base = @include_deleted ? @context.folders.with_deleted : @context.folders
      base.includes(managing_group_folder: :group_accesses, folder_applicability: :applicable_to_workspace_accesses)
    end

    def group_access_scopes
      folders.where(group_accesses: { group_id: groups })
    end

    def client_access_scopes
      folders.where(applicable_to_workspace_accesses: { workspace_id: user_workspaces })
    end

    def no_group_access_scopes
      folders.where(group_accesses: { group_id: nil })
    end

    def no_access_scopes
      no_group_access_scopes.where(workspace_id: user_workspaces)
    end

    def user_workspaces
      @user.workspaces.present? ? @user.workspaces.pluck(:display_id) : nil
    end

    def folders_and_descendants
      @account.solution_folder_hierarchy_allowed? ? parent_scoper.or(descendants) : parent_scoper
    end

    def descendants
      @account.folders.where(id: Solution::Folder.with_roots(parent_scoper).ids)
    end
  end
end
