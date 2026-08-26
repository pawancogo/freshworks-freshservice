# frozen_string_literal: true

module Articles
  class AttachmentAssociationHandler
    include EmberCloudFilesHelper

    def initialize(item:, attachments:, cloud_files:)
      @item = item
      @attachments = attachments
      @cloud_files = cloud_files
    end

    def valid?
      within_attachment_limit?
    end

    def call
      private_api? ? associate_private_attachments : associate_public_attachments
    end

    private

    def associate_private_attachments
      associate_attachments
      attachment_builder(@item, @item.attachments, @cloud_files)
    end

    def associate_public_attachments
      refrence = Solution::Article.new
      build_normal_attachments(refrence, @attachments.map { |att| { resource: att } })
      refrence.attachments.each { |attachment| @item.attachments << attachment }
    end

    def private_api?
      Current.private_api?
    end

    def within_attachment_limit?
      total_size <= AccountConstants.max_attachment_size_limit.megabytes
    end

    def total_size
      if private_api?
        valid_attachments.sum(&:content_file_size)
      else
        current_version_attachments_size + params_attachment_size
      end
    end

    def params_attachment_size
      (@attachments || []).sum(&:size)
    end

    def valid_attachments
      @valid_attachments ||= Account.current.attachments.where(id: @attachments)
    end

    def current_version_attachments_size
      @item&.current_version&.attachments&.sum(&:content_file_size).to_i
    end

    def associate_attachments
      valid_attachments.select(&:standalone?).each { |attachment| @item.attachments << attachment }
    end

    def current_account
      Account.current
    end
  end
end
