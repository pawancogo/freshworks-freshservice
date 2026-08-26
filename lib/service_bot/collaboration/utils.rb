# frozen_string_literal: true
module ServiceBot
  module Collaboration
    module Utils
      def transform_messages(messages_array)
        messages_array.each do |message|
          transform_message(message)
        end
      end

      def strip_markdown_from_message_body(message)
        message['body'] = strip_markdown_text(message['body'])
        message
      end

      def transform_message(message)
        message['body'] = ActionController::Base.helpers.sanitize(transform_markdown_body(message['body']), attributes: %w[style href])
        message
      end

      def context_item
        @_context_item ||= @account.safe_send(@context).find_by(display_id: @context_id)
      end

      private

      def strip_markdown_text(markdown)
        mentions = "ServiceBot::Collaboration::Constants::#{@params[:tool].upcase}_MENTIONS".constantize
        mentions.each do |mention|
          markdown = markdown.gsub(Regexp.new("#{mention}(.*?)>")) do |result|
            result[mention.length..-2]
          end
        end
        MarkdownUtils.markdown_to_text(markdown)
      end

      def transform_markdown_body(markdown)
        mentions = "ServiceBot::Collaboration::Constants::ENCODED_#{@params[:tool].upcase}_MENTIONS".constantize
        html_text = MarkdownUtils.markdown_to_html(markdown)
        mentions.each do |mention|
          html_text = html_text.gsub(Regexp.new("#{mention}(.*?)&gt;")) do |result|
            "<strong #{ServiceBot::Collaboration::Constants::MENTION_STYLE}>#{result[mention.length..-5]}</strong>"
          end
        end
        html_text
      end
    end
  end
end
