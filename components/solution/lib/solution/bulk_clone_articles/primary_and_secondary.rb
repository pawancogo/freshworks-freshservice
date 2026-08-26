# frozen_string_literal: true

module Solution
  class BulkCloneArticles
    class PrimaryAndSecondary
      def initialize(args)
        @args = args.with_indifferent_access
        @account = Account.current
      end

      def call
        clone_primary_and_secondary_articles
      end

      private

      def clone_primary_and_secondary_articles
        articles.each do |article|
          parent_article = article.parent? ? article : article.parent
          cloned_article = clone_parent(parent_article)
          if cloned_article && @args[:include_translated] && parent_article.children.any?
            clone_secondary_articles(parent_article, cloned_article)
          else
            Rails.logger.error("Failed to clone article #{parent_article.id}")
          end
        end
      end

      def clone_parent(parent_article)
        Solution::Article::Clone.new(article: parent_article, destination_folder_id: @args[:destination_folder_id]).call
      end

      def clone_secondary_articles(parent_article, cloned_article)
        Solution::Article::CloneChildren.new(parent_article_id: parent_article.id, cloned_parent_article_id: cloned_article.id).call
      end

      def articles
        @articles ||= @account.solution_articles.where(id: @args[:article_ids])
      end
    end
  end
end
