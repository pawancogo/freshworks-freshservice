# frozen_string_literal: true

module ServiceBot
  module Message
    module PayloadTypeResolver
      def dm_or_streaming_payload(template:, template_params:, context: nil)
        base_context = context.presence || @params.dig(:metadata, :channel_context) || @params[:channel_context]
        sid = valid_stream_id
        ServiceBot::Actions::MessagePayloadFactory.new(
          context: sid ? base_context.merge(stream_id: sid) : base_context,
          template: template,
          template_params: template_params
        ).public_send(sid ? :teams_streaming_payload : :teams_dm_payload)
      end

      private

      # Freddy channel callbacks use root `channel_context`; A3 uses `metadata.channel_context`
      # (MS Teams A3 also merges root `channel_context` in `Msteams::MessageReceived#call`).
      def fs_request_id_for_stream_entity
        @params.dig(:channel_context, :fs_request_id) || @params.dig(:metadata, :channel_context, :fs_request_id)
      end

      def draft_key
        @draft_key ||= Redis::RedisKeys::STREAM_ENTITY % { account_id: Account.current.id, reference_id: "TYPING:#{fs_request_id_for_stream_entity}" }
      end

      def consumed_stream_id
        sid = BaseRedis.get_key(draft_key).presence
        BaseRedis.remove_key(draft_key) if sid.present?
        sid
      end

      def valid_stream_id
        sid = consumed_stream_id
        return sid if sid.present? && sid != ServiceBot::INVALID_STREAM_ID
        Rails.logger.info("No valid stream ID found for request id: #{@params.dig(:channel_context, :fs_request_id)}")
        nil
      end
    end
  end
end
