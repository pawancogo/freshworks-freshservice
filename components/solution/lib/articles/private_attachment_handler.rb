# frozen_string_literal: true

module Articles
  class PrivateAttachmentHandler
    include EmberCloudFilesHelper
    include AttachmentHandlerCommon

    def initialize(params:)
      @article = params[:article]
      @attachments = params[:attachments]
      @cloud_files = params[:cloud_attachments]
      @updated_attachment_ids = []
      @cloud_file_ids_before_update = @article&.cloud_files&.map(&:id) || []
    end

    private

    def associate_attachments
      return unless attachment_params_present?
      associate_and_duplicate_attachments
      attachment_builder(@article, @article.attachments, @cloud_files)
    end

    def associate_and_duplicate_attachments
      valid_attachments.each do |attachment|
        if attachment.standalone?
          @article.attachments << attachment
          @updated_attachment_ids << attachment.id
        elsif belongs_to_current_article?(attachment)
          @updated_attachment_ids << attachment.id
        else
          duplicated = duplicate_and_associate(attachment)
          @updated_attachment_ids << duplicated.id
        end
      end
    end

    def duplicate_and_associate(attachment)
      duplicated_attachment = @article.attachments.build(
        content: attachment.resource,
        content_file_name: attachment.content_file_name,
        skip_virus_detection: true,
        uploaded_by: User.current.id,
        account_id: current_account.id
      )
      duplicated_attachment.save!
      duplicated_attachment
    end

    def belongs_to_current_article?(attachment)
      attachment.attachable_id == @article.id && attachment.attachable_type == @article.class.name
    end

    def valid_attachments
      @valid_attachments ||= current_account.attachments.where(id: @attachments)
    end

    def total_size
      valid_attachments.sum(&:content_file_size)
    end

    def assign_article_version_params
      @article.attachment_params = {
        private_attachments: {
          cloud_file_ids_before_update: @cloud_file_ids_before_update,
          attachments: @updated_attachment_ids,
          cloud_attachments: @cloud_files
        }
      }
    end
  end
end
