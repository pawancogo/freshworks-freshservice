# frozen_string_literal: true

module Articles
  class PublicAttachmentHandler
    include EmberCloudFilesHelper
    include AttachmentHandlerCommon

    def initialize(params:)
      @article = params[:article]
      @attachments = params[:attachments]
      @cloud_files = params[:cloud_attachments]
      @attachment_ids_before_update = @article&.attachments&.map(&:id) || []
    end

    private

    def associate_attachments
      return unless attachment_params_present?
      reference = Solution::Article.new
      build_normal_attachments(reference, @attachments.map { |att| { resource: att } })
      reference.attachments.each { |attachment| @article.attachments << attachment }
    end

    def total_size
      current_version_attachments_size + params_attachment_size
    end

    def params_attachment_size
      (@attachments || []).sum(&:size)
    end

    def current_version_attachments_size
      @article&.current_version&.attachments&.sum(&:content_file_size).to_i
    end

    def assign_article_version_params
      @article.attachment_params = {
        public_attachments: {
          attachments: @attachments,
          cloud_attachments: @cloud_files,
          attachment_ids_before_update: @attachment_ids_before_update
        }
      }
    end
  end
end
