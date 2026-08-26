# frozen_string_literal: true
module TimeOff
  module Services
    class FetchTimeOffFromRedis < ::ApplicationService
      attr_reader :account_id, :time, :redis_keys

      def initialize(account_id: Account.current&.id, time: Time.zone.now, redis_keys: RedisKeys)
        @account_id = account_id
        @time = time
        @redis_keys = redis_keys
      end

      def call
        [query_before_start, query_after_end]
      end

      private

      def query_before_start
        query_redis(:start, 0, time.to_i)
      end

      def query_after_end
        query_redis(:end, time.to_i, (time + 365.days).to_i)
      end

      def query_redis(type, start, stop)
        BaseRedis.zrangebyscore(
          keys(type: type),
          start,
          stop
        )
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
