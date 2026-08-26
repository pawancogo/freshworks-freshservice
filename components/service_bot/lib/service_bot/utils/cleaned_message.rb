# frozen_string_literal: true

module ServiceBot
  module Utils
    class CleanedMessage
      def initialize(text:)
        @text = text.to_s
      end

      def build
        @text
          .then { |text| strip_slack_links(text) }
          .then { |stripped| MarkdownUtils.markdown_to_html(stripped) }
          .then { |html| style_img_tags(html) }
      end

      private

      # Removes Slack archives links from the message, if there is an attachment.
      def strip_slack_links(content)
        content.gsub(ServiceBot::SLACK_ARCHIVE_LINK_REGEX, '')
      end

      # Adds <br> tags before and after <img> tags and applies inline styling
      # to make inline images display clearly in the chat bubble.
      def style_img_tags(content)
        content.gsub(/<img((?!style)[^>]*)>/i, '<br><img\1 style="max-width: 300px; height: auto; border-radius: 4px;"><br>')
      end
    end
  end
end
