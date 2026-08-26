# frozen_string_literal: true

module Solution
  class BulkCloneArticles
    def initialize(params:)
      @params = params
      @account = Account.current
    end

    def call
      enqueue_bulk_clone_job
    end

    def success?
      unprivileged_count.zero?
    end

    def partial_response_summary
      {
        success: "partial",
        total_count: requested_article_ids.size,
        unprivileged_count: unprivileged_count
      }
    end

    private

    def unprivileged_count
      requested_article_ids.size - privileged_articles.size
    end

    def requested_article_ids
      @_requested_article_ids ||= @params.dig(:solution_article, :ids) || @params[:ids]
    end

    def privileged_articles
      folder_ids = Solution::Folder.all_visible_and_managing_folders(@account).ids
      @_privileged_articles ||= @account.solution_articles.where(id: requested_article_ids, folder_id: folder_ids)
    end

    def enqueue_bulk_clone_job
      return if privileged_articles.empty?
      SidekiqWorker.enqueue(
        Solution::Article::BulkCloneArticlesWorker,
        article_ids: privileged_articles.ids,
        destination_folder_id: @params[:destination_folder_id],
        include_translated: @params[:include_translated]
      )
    end
  end
end
