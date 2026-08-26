# frozen_string_literal: true

module Solution
  class Article
    class IncrementCountWorker < BaseWorker
      sidekiq_options queue: :solution_article_update

      def perform(args)
        set_current_user(args)
        Solution::Article::IncrementCounter.new(params: args.with_indifferent_access).call
      end
    end
  end
end
