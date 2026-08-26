# frozen_string_literal: true
module Solution
  class Folder
    class MoveDescendantArticlesToRootWorker < BaseWorker
      sidekiq_options queue: :solution_article_update

      def perform(args)
        Solution::Folder::MoveDescendantArticlesToRoot.new.call
      end
    end
  end
end
