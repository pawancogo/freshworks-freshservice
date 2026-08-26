# frozen_string_literal: true

module ServiceBot
  module Message
    module Slack
      module StreamingMessageHandler
        include ServiceBot::Message::Scope

        def post_or_update_message(payload)
          if stream_id.present?
            ServiceBot::Actions::UpdateMessage.new(payload: payload).call
            clear_stream_id
          else
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end
        end

        private

        def channel_context
          stream_id.present? ? @params.dig(:channel_context).merge(stream_id: stream_id) : @params.dig(:channel_context)
        end

        def reference_id
          "TYPING:#{@params.dig(:channel_context, :fs_request_id)}"
        end

        def draft_key
          Redis::RedisKeys::STREAM_ENTITY % { account_id: Account.current.id, reference_id: reference_id }
        end

        def stream_id
          BaseRedis.get_key(draft_key).presence
        end

        def clear_stream_id
          BaseRedis.remove_key(draft_key)
        end
      end
    end
  end
end
