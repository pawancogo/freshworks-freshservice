# frozen_string_literal: true

module Solution
  class Article
    class CloneChildren
      def initialize(parent_article_id:, cloned_parent_article_id:)
        @parent_article_id = parent_article_id
        @cloned_parent_article_id = cloned_parent_article_id
      end

      def call
        clone_children
      end

      private

      def clone_children
        return unless parent_article && cloned_parent_article
        parent_article.children.each do |child_article|
          Solution::Article::Clone.new(
            article: child_article,
            destination_folder_id: cloned_parent_article.folder_id,
            parent: cloned_parent_article
          ).call
        end
      end

      def parent_article
        @parent_article ||= Solution::Article.find_by(id: @parent_article_id)
      end

      def cloned_parent_article
        @cloned_parent_article ||= Solution::Article.find_by(id: @cloned_parent_article_id)
      end
    end
  end
end
