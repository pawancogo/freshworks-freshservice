# frozen_string_literal: true
module TimeOff
  module Services
    class UpdateRedis < ::ApplicationService
      attr_reader :account_id, :time_off, :redis_keys

      def initialize(time_off:, account_id: Account.current&.id, redis_keys: RedisKeys)
        @account_id = account_id
        @time_off = time_off
        @redis_keys = redis_keys
      end

      def call
        update_redis
      end

      private

      def update_redis
        BaseRedis.set_others_sorted_key(keys(type: :start), time_off.start_date.to_i, "#{time_off.user_id}:#{time_off.id}")
        BaseRedis.set_others_sorted_key(keys(type: :end), time_off.end_date.to_i, "#{time_off.user_id}:#{time_off.id}")
      end

      def keys(type:)
        @_keys ||= {
          start: redis_keys.time_off_start(account_id: account_id),
          end: redis_keys.time_off_end(account_id: account_id)
        }
        @_keys[type]
      end
    end
  end
end
