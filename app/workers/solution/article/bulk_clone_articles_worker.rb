# frozen_string_literal: true

module Solution
  class Article
    class BulkCloneArticlesWorker < BaseWorker
      sidekiq_options queue: :solution_article_update

      def perform(args)
        set_current_user(args)
        Solution::BulkCloneArticles::PrimaryAndSecondary.new(args).call
      end
    end
  end
end
