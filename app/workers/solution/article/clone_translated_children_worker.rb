# frozen_string_literal: true

module Solution
  class Article
    class CloneTranslatedChildrenWorker < BaseWorker
      sidekiq_options queue: :solution_article_update

      # clean this worker as part of the erm mee_article_clone cleanup
      def perform(args)
        set_current_user(args)
        Solution::BulkCloneChildren.new(args.with_indifferent_access).call
      end
    end
  end
end
