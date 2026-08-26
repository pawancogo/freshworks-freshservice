# frozen_string_literal: true

module ServiceBot
  module MessageFailureHandler
    class Streaming
      def initialize(input = {})
        @params = input[:params].with_indifferent_access
      end

      def call
        return if existing_stream_id.present?
        BaseRedis.set_key_and_expiry(draft_key, ServiceBot::INVALID_STREAM_ID, 3.minutes)
      end

      private

      def draft_key
        @draft_key ||= Redis::RedisKeys::STREAM_ENTITY % { account_id: Account.current.id, reference_id: reference_id }
      end

      def reference_id
        @reference_id ||= @params.dig(:item, :reference_id)
      end

      def existing_stream_id
        @existing_stream_id ||= BaseRedis.get_key(draft_key)
      end
    end
  end
end
