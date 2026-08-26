# frozen_string_literal: true

require 'byebug'
module ServiceBot
  module Utils
    class ConversationEntryBuilder
      def initialize(params:, entry:, fs_attachments:)
        @params = params
        @entry = entry
        @fs_attachments = fs_attachments
      end

      def build
        {
          "message" => cleaned_message,
          "name" => @entry["user_type"].eql?("user") ? User.current.name : 'Servicebot',
          "timestamp" => convert_to_user_timezone,
          "attachments" => attachments_with_fresh_url
        }.compact
      end

      private

      def cleaned_message
        return MarkdownUtils.markdown_to_html(@entry["message"].to_s) unless Account.current.mee_multi_modal_support?
        replace_image_urls_with_fs_urls(ServiceBot::Utils::CleanedMessage.new(text: @entry["message"]).build)
      end

      def replace_image_urls_with_fs_urls(html)
        html.to_s.scan(/<img[^>]+src="([^"]+)"/i).flatten.each do |url|
          fs_url = attachments_handler.fs_url_for_file_name(File.basename(URI.parse(url).path))
          html.gsub!(url, fs_url) if fs_url
        end
        html
      end

      def convert_to_user_timezone
        time_zone = @params.dig("app_users", 0, "profile", "timezone")
        Time.iso8601(@entry["timestamp"]).in_time_zone(time_zone).iso8601
      end

      def attachments_with_fresh_url
        return [] unless Account.current.mee_multi_modal_support?
        attachments_handler.fs_url_replaced_attachments
      end

      def attachments_handler
        @attachments_handler ||= ServiceBot::Utils::AttachmentsHandler.new(fs_attachments: @fs_attachments, attachments_per_message: @entry["attachments"] || [])
      end
    end
  end
end
