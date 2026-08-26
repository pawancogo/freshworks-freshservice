# frozen_string_literal: true

module Solution
  class ArticleVersion < ApplicationRecord
    class PublishedIds
      def initialize(versions:)
        @versions = versions
        @article = versions.first&.article
      end

      def call
        return {} if @versions.empty?

        published_ids
      end

      private

      def published_ids
        result = {}
        next_published_id = next_published&.id

        @versions.each do |version|
          if version.published?
            result[version.id] = nil
            next_published_id = version.id
          else
            result[version.id] = next_published_id
          end
        end

        result
      end

      def next_published
        @next_published ||= Solution::ArticleVersion
          .where(status: Solution::ArticleVersion.statuses[:published])
          .where('id > ?', @versions.first&.id)
          .where(article_id: @article&.id)
          .order(id: :asc)
          .limit(1)
          .first
      end
    end
  end
end
