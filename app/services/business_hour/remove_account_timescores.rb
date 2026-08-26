# frozen_string_literal: true
module BusinessHour
  class RemoveAccountTimescores
    attr_reader :account_id, :shard_name, :redis_util

    def initialize(account_id:, shard_name: , redis_util: BusinessHour::RedisUtil)
      @account_id = account_id
      @shard_name = shard_name
      @redis_util = redis_util
    end

    def call
      redis_keys.each do |key|
        redis_key = key % { shard_name: shard_name }

        members_to_remove = fetch_members_to_remove(redis_key)
        remove_members_from_redis(redis_key, members_to_remove) unless members_to_remove.empty?
      end
    end

    private

    def redis_keys
      [
        Redis::RedisKeys::BUSINESS_HOUR_ON,
        Redis::RedisKeys::BUSINESS_HOUR_OFF,
        Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_ON,
        Redis::RedisKeys::FULLWEEK_BUSINESS_HOUR_HOLIDAY_OFF
      ]
    end

    def fetch_members_to_remove(redis_key)
      members = redis_util.fetch_members(redis_key)
      members.select { |member| member.start_with?("#{account_id}:") }
    end

    def remove_members_from_redis(redis_key, members_to_remove)
      redis_util.remove(redis_key, members_to_remove)
    end
  end
end
