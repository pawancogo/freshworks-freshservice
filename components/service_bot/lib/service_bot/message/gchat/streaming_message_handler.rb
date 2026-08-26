# frozen_string_literal: true

# GChat counterpart of +Message::Slack::StreamingMessageHandler+.
#
# Lets a freddy callback handler post the *final* response card with a single call:
# if the loading-intent typing card is still in flight (its FreshConnect msg id is
# cached in Redis under the +TYPING:<fs_request_id>+ key), the final card REPLACES
# it via +PUT /ext-messages/:stream_id+; otherwise we POST a fresh card.
#
# Unlike the Slack mixin, this is unconditionally enabled — gchat streaming has no
# feature flag (per product, streaming is part of the gchat experience whenever the
# integration is on).
module ServiceBot
  module Message
    module Gchat
      module StreamingMessageHandler
        include ServiceBot::Message::Scope

        def post_or_update_message(payload)
          current_stream_id = stream_id
          if current_stream_id.present?
            ServiceBot::Actions::UpdateMessage.new(payload: payload.merge(stream_id: current_stream_id)).call
            clear_stream_id
          else
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end
        end

        private

        def channel_context
          current_stream_id = stream_id
          base_context = @params.dig(:channel_context)
          current_stream_id.present? ? base_context.merge(stream_id: current_stream_id) : base_context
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
