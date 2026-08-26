# frozen_string_literal: true

module Solution
  class ArticleFilterScope
    def initialize(articles:, params:)
      @account = Account.current
      @articles = articles
      @params = params
    end

    def call
      workspace_filtered_articles.where(whitelisted_filterable_params)
    end

    private

    def workspace_filtered_articles
      case
        when @params[:included_workspaces].present?
          @articles.where(folder_id: included_folder_ids)
        when @params[:excluded_workspaces].present?
          @articles.where(folder_id: excluded_folder_ids)
        else
          @articles
      end
    end

    def whitelisted_filterable_params
      { language: nil }.merge!( @params.slice(:language, :status, :outdated) )
    end

    def included_folder_ids
      workspace_ids = @params[:included_workspaces].split(',').map(&:to_i) << Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      @account.accesses.joins(:applicable_to_workspace_accesses)
              .where(applicable_to_workspace_accesses: { workspace_id: workspace_ids })
              .where(accessible_type: 'Solution::FolderApplicability')
              .pluck(:accessible_id)
    end

    def excluded_folder_ids
      workspace_ids = @params[:excluded_workspaces].split(',').map(&:to_i) << Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      @account.accesses.joins(:applicable_to_workspace_accesses)
              .where.not(applicable_to_workspace_accesses: { workspace_id: workspace_ids })
              .where(accessible_type: 'Solution::FolderApplicability')
              .pluck(:accessible_id)
    end
  end
end
