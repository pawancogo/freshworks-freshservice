# frozen_string_literal: true

module ServiceBot
  module Gchat
    # GChat uses format "spaces/{space}/messages/{id}" and "spaces/{space}/threads/{threadId}".
    # Message id can be "threadId.messageId" - when threadId == messageId, it's the parent (first message).
    # Aligns with Slack (channel_thread_id.blank? = parent) and MS Teams (channel_message_id == channel_thread_id = parent).
    class ThreadHelper
      class << self
        def parent_message?(channel_message_id:, channel_thread_id:)
          return true if channel_thread_id.blank?

          msg_id = message_id_part(channel_message_id)
          return true if msg_id.blank?

          # Format "threadId.messageId": parent when both parts are same (message starts the thread)
          parts = msg_id.to_s.split('.')
          parts.size == 2 && parts[0] == parts[1]
        end

        # When channel_thread_id is blank, derive from channel_message_id (like Slack).
        # Format "spaces/X/messages/A.B" -> "spaces/X/threads/A" or use full message path if no dot.
        def resolve_channel_thread_id(channel_message_id:, channel_thread_id:)
          return channel_thread_id if channel_thread_id.present?

          msg_id = message_id_part(channel_message_id)
          return channel_message_id if msg_id.blank?

          parts = msg_id.to_s.split('.')
          thread_part = parts[0]
          return channel_message_id if thread_part.blank?

          # "spaces/X/messages/A.B" -> "spaces/X/threads/A"
          channel_message_id.to_s.sub(%r{/messages/[^/]+\z}, "/threads/#{thread_part}")
        end

        private

        def message_id_part(channel_message_id)
          return nil if channel_message_id.blank?

          channel_message_id.to_s.split('/').last
        end
      end
    end
  end
end
