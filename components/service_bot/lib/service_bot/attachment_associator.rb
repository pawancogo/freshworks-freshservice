# frozen_string_literal: true

module ServiceBot
  module AttachmentAssociator
    extend EmberCloudFilesHelper
    MAX_ATTACHMENT_SIZE_BYTES = 40.megabytes

    def self.associate(attachments, shared: false, model:)
      associate_attachments(attachments, shared, model)
    end

    def self.limited_attachment_ids(attachments)
      return [] if attachments.blank?
      cumulative_size = 0
      valid_ids = []
      attachments.each do |attachment|
        size = attachment.content_file_size.to_i
        break if cumulative_size + size > MAX_ATTACHMENT_SIZE_BYTES
        cumulative_size += size
        valid_ids << attachment.id
      end
      valid_ids
    end
  end
end
