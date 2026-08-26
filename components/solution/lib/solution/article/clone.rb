# frozen_string_literal: true

module Solution
  class Article
    class Clone
      def initialize(article:, destination_folder_id:, parent: nil)
        @article = article
        @destination_folder_id = destination_folder_id
        @parent = parent
      end

      def call
        Solution::Article.transaction do
          cloned_article.save!
        end
        cloned_article
      rescue StandardError => e
        Rails.logger.error("Article clone failed: #{e.message}")
        nil
      end

      private

      def cloned_article
        @_cloned_article ||= begin
          new_cloned_article = Solution::Article.new(article_params)
          new_cloned_article.tags = @article.tags
          clone_attachments(new_cloned_article)
          new_cloned_article
        end
      end

      def article_params
        {
          title: "Copy of #{@article.title}".truncate(240),
          description: @article.description,
          folder_id: @destination_folder_id,
          user_id: User.current.id,
          modified_by: User.current.id,
          account_id: @article.account_id,
          workspace_id: @article.workspace_id,
          status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft],
          keywords: @article.keywords,
          language: @article.language,
          art_type: @article.art_type,
          parent: @parent,
          outdated: false
        }
      end

      def attachments
        @_attachments ||= @article.attachments_from_version
      end

      def cloud_files
        @_cloud_files ||= @article.cloud_attachments_from_version
      end

      def clone_attachments(new_cloned_article)
        return if attachments.empty? && cloud_files.empty?
        Articles::AttachmentAssociationHandlerV2.new(
          params: {
            article: new_cloned_article,
            attachments: attachments.map(&:id),
            cloud_attachments: cloud_file_params
          }
        ).call
      end

      def cloud_file_params
        cloud_files.map do |cf|
          {
            attachment_url: cf.url,
            name: cf.filename,
            provider: cf.application.name
          }.with_indifferent_access
        end
      end
    end
  end
end
