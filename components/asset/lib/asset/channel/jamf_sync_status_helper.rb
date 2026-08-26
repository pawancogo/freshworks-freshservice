# frozen_string_literal: true
module Asset
  module Channel
    module JamfSyncStatusHelper
      SYNC_STATUS = {
        'IN_PROGRESS' => 0,
        'COMPLETED' => 1,
        'FAILED' => 2
      }

      def sync_status_redis_key(account_id, config_id)
        Itil::RedisKeys::JAMF_SYNC_STATUS % { account_id: account_id, config_id: config_id }
      end

      def sync_status_key_exists?(account_id, config_id)
        sync_status_key = sync_status_redis_key(account_id, config_id)
        BaseRedis.key_exists?(sync_status_key)
      end

      def job_counter_redis_key(account_id, config_id)
        Itil::RedisKeys::JAMF_SYNC_JOBS_COUNTER % { account_id: account_id, config_id: config_id }
      end

      def set_sync_status(account_id, config_id, status)
        sync_status_key = sync_status_redis_key(account_id, config_id)
        BaseRedis.set_key(sync_status_key, status)
      end

      def get_sync_status(account_id, config_id)
        sync_status_key = sync_status_redis_key(account_id, config_id)
        BaseRedis.get_key(sync_status_key)
      end

      def reset_sync_jobs_counter(account_id, config_id)
        sync_job_counter_key = job_counter_redis_key(account_id, config_id)
        BaseRedis.set_key(sync_job_counter_key, 0)
      end

      def increment_sync_jobs_counter(account_id, config_id)
        sync_job_counter_key = job_counter_redis_key(account_id, config_id)
        BaseRedis.incr_key(sync_job_counter_key)
      end

      def decrement_sync_jobs_counter(account_id, config_id)
        sync_job_counter_key = job_counter_redis_key(account_id, config_id)
        BaseRedis.decr_key(sync_job_counter_key)
      end
    end
  end
end
