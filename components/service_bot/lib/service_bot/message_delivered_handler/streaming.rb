# frozen_string_literal: true

module ServiceBot
  module MessageDeliveredHandler
    class Streaming
      def initialize(input = {})
        @params = input[:params].with_indifferent_access
      end

      def call
        return unless stream_id && reference_id
        return if valid_stream_exists?
        BaseRedis.set_key_and_expiry(draft_key, stream_id, 3.minutes)
      end

      private

      def draft_key
        @draft_key ||= Redis::RedisKeys::STREAM_ENTITY % { account_id: Account.current.id, reference_id: reference_id }
      end

      def stream_id
        @params.dig(:item, :ext_ch_msg_id)
      end

      def reference_id
        @reference_id ||= @params.dig(:item, :reference_id)
      end

      def existing_stream_id
        @existing_stream_id ||= BaseRedis.get_key(draft_key)
      end

      def valid_stream_exists?
        existing_stream_id.present? && existing_stream_id != ServiceBot::INVALID_STREAM_ID
      end
    end
  end
end
