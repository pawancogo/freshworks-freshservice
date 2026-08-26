# frozen_string_literal: true
module TimeOff
  module Services
    class RemoveFromRedis < ::ApplicationService
      attr_reader :account_id, :time_off, :redis_keys

      def initialize(time_off:, account_id: Account.current&.id, redis_keys: RedisKeys)
        @account_id = account_id
        @time_off = time_off
        @redis_keys = redis_keys
      end

      def call
        remove_from_redis
      end

      private

      def remove_from_redis
        BaseRedis.remove_others_sorted_key(keys(type: :start), "#{time_off.user_id}:#{time_off.id}")
        BaseRedis.remove_others_sorted_key(keys(type: :end), "#{time_off.user_id}:#{time_off.id}")
      end

      def keys(type:)
        memoized_keys[type]
      end

      def memoized_keys
        @_memoized_keys ||= {
          start: redis_keys.time_off_start(account_id: account_id),
          end: redis_keys.time_off_end(account_id: account_id)
        }
      end
    end
  end
end
