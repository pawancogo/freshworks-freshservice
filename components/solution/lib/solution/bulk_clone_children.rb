# frozen_string_literal: true

module Solution
  class BulkCloneChildren
    def initialize(args)
      @args = args
    end

    # clean this service as part of the erm mee_article_clone cleanup
    def call
      cloned_article_mapping.each do |parent_article_id, cloned_parent_article_id|
        Solution::Article::CloneChildren.new(
          parent_article_id: parent_article_id,
          cloned_parent_article_id: cloned_parent_article_id
        ).call
      end
    end

    private

    def cloned_article_mapping
      @args[:article_mapping] || {}
    end
  end
end
