# frozen_string_literal: true

module Solution
  class Folder
    class UnmapPortalWorker < BaseWorker
      sidekiq_options queue: :solution_article_update

      def perform(args)
        Solution::Folder::UnmapPortal.new(params: args).call
      end
    end
  end
end
