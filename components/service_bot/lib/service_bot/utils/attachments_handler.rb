# frozen_string_literal: true

module ServiceBot
  module Utils
    class AttachmentsHandler
      def initialize(fs_attachments:, attachments_per_message:)
        @message_attachments = attachments_per_message
        @fs_attachments = fs_attachments
      end

      def fs_url_replaced_attachments
        Array(@message_attachments).map do |attachment|
          {
            "id" => attachment["id"],
            "file_name" => attachment["file_name"],
            "url" => @fs_attachments[attachment["id"]]&.canonical_url || attachment["url"],
            "file_size" => attachment["file_size"]
          }
        end
      end

      def fs_url_for_file_name(file_name)
        matched_attachment = Array(@message_attachments).find { |a| a["file_name"] == file_name }
        return unless matched_attachment
        @fs_attachments[matched_attachment["id"]]&.canonical_url
      end
    end
  end
end
