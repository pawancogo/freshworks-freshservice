# frozen_string_literal: true
module AgentAvailability
  module Account
    class RedisKeyUtil
      REDIS_KEYS = {
        holiday: {
          on: Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_ON,
          off: Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_OFF
        },
        workday: {
          on: Redis::RedisKeys::BUSINESS_HOUR_ON,
          off: Redis::RedisKeys::BUSINESS_HOUR_OFF
        }
      }

      class << self
        def build_key(day_type:, type:, shard:)
          day_type_keys = REDIS_KEYS[day_type.to_sym]
          raise ArgumentError, 'Invalid day type' if day_type_keys.nil?

          day_type_keys[type.to_sym] % { shard_name: shard }
        end
      end
    end
  end
end
