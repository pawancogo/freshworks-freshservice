# frozen_string_literal: true
module AgentAvailability
  class JobStatusTracker
    EXPIRY_TIME = 300

    class << self
      def shard_already_processed?(time_score, shard)
        BaseRedis.sismember?(shard_key(time_score), shard)
      end

      def mark_shard_as_processed(time_score, shard)
        key = shard_key(time_score)
        BaseRedis.sadd(key, shard)
        set_expiry_if_needed(key)
      end

      def batch_already_processed?(key, account_id)
        account_id.to_i < last_processed_account_id(key)
      end

      def update_last_processed_account(key, account_id)
        BaseRedis.set_key(key, account_id)
        set_expiry_if_needed(key)
      end

      def last_processed_account_key(day_type, type, shard, time_score)
        key_name = "#{day_type}_AVAILABILITY_#{type}_ACCOUNTS".upcase
        Redis::RedisKeys.const_get(key_name) % { shard_name: shard, score: time_score }
      end

      private

      def shard_key(time_score)
        Redis::RedisKeys::AGENT_AVAILABILITY_PROCESSED_SHARDS % { score: time_score }
      end

      def set_expiry_if_needed(key)
        set_expiry(key) if expiry_not_set?(key)
      end

      def last_processed_account_id(key)
        BaseRedis.get_key(key).to_i
      end

      def set_expiry(key)
        BaseRedis.set_expiry(key, EXPIRY_TIME)
      end

      def expiry_not_set?(key)
        BaseRedis.get_expiry(key) == -1
      end
    end
  end
end
