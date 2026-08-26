# frozen_string_literal: true

module ServiceBot
  module Utils
    class AttachmentRepository
      def initialize(params:)
        @params = params
        @attachments = @params[:attachments]
      end

      def saved_attachments
        @attachments.each_with_object({}) do |attachment, hash|
          next unless AttachmentValidator.valid?(attachment)

          attachment_entity = prepared_attachment(attachment)
          hash[attachment["id"]] = attachment_entity if attachment_entity&.save
        end
      end

      private

      def url_handler(attachment)
        AttachmentUrlHandler.new(params: url_handler_params.merge(attachment: attachment))
      end

      def url_handler_params
        {
          channel_type: @params[:channel_type],
          channel_unique_id: @params[:channel_unique_id]
        }
      end

      def prepared_attachment(attachment)
        attachment["url"] = url_handler(attachment).active_url
        AttachmentObjectBuilder.new(attachment: attachment).build
      end

      module AttachmentValidator
        def self.valid?(attachment)
          attachment["id"].present? && attachment["file_name"].present?
        end
      end
    end
  end
end
