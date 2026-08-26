# frozen_string_literal: true

module Solution
  class TrashController < Solution::ApplicationController
    include SoftDeleteSharedConcern

    skip_before_action :load_object, only: [:meta]
    before_action :check_soft_delete_feature, only: [:meta]

    def meta
      render_data({ count: trash_meta_counts }, status: :ok)
    end

    private

    # Same permission as articles list (fetch_articles for filter=trash): only count items in visible-or-managing folders (and their descendants).
    def trash_meta_counts
      {}.tap do |counts|
        folders = trash_accessible_folders.from_non_archived_workspaces
        articles_scope = current_account.solution_articles.from_non_archived_workspaces.only_deleted.where(language: params[:language])
        articles_scope = articles_scope.where(folder: folders) unless current_user.agent.all_solutions_permission
        counts[:articles] = articles_scope.count
        counts[:folders] = folders.only_deleted.count
        counts[:categories] = current_account.solution_categories.from_non_archived_workspaces.only_deleted.count
      end
    end

    # Same folder permission as get-articles (fetch_articles for filter=trash): visible + managing folders including deleted, plus all descendants.
    def trash_accessible_folders
      @_trash_accessible_folders ||= begin
        root_folders = Solution::Folder.all_visible_and_managing_folders(current_account).with_deleted
        Solution::Folder.include_deleted_descendants(root_folders)
      end
    end
  end
end
