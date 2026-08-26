# frozen_string_literal: true
require 'open-uri'

module ServiceBot
  module Utils
    class AttachmentObjectBuilder
      def initialize(attachment:)
        @attachment = attachment
      end

      def build
        return nil unless encoded_data

        Account.current.attachments.standalone.build(
          content: encoded_data,
          content_file_name: @attachment["file_name"],
          content_content_type: MIME::Types.type_for(@attachment["file_name"]).first.to_s,
          content_file_size: @attachment["file_size"].to_i
        )
      end

      private

      def encoded_data
        content = URI.parse(@attachment["url"]).open.read
        mime = MIME::Types.type_for(@attachment["url"]).first.to_s
        "data:#{mime};base64,#{Base64.strict_encode64(content)}"
      rescue => e
        Rails.logger.warn("Failed to encode attachment from URL: #{@attachment["url"]}, error: #{e.class} - #{e.message}")
        nil
      end
    end
  end
end
