# frozen_string_literal: true
module InstanceManagementClient
  module RedisUtil
    EXPIRY_TIME = 1.day.to_i

    def im_sdk_clone_base_key(account_id, config_set_id, service_id)
      ::Itil::RedisKeys::IM_SDK_CLONE_BASE % { account_id: account_id, config_id: config_set_id, service_id: service_id }
    end

    # Increment the processed config count
    def incr_redis_processed_data_count(account_id, config_set_id, service_id)
      redis_key = im_sdk_clone_base_key(account_id, config_set_id, service_id)
      BaseRedis.incr_value_of_hash_key(redis_key, 'PROCESSED_COUNT', 1)
      BaseRedis.set_expiry(redis_key, EXPIRY_TIME)
    end

    # Get the processed config count
    def get_processed_data_count(account_id, config_set_id, service_id)
      key = im_sdk_clone_base_key(account_id, config_set_id, service_id)
      BaseRedis.get_value_from_hash_key(key, 'PROCESSED_COUNT').to_i
    end

    # Update last activity time
    def update_redis_last_activity_time(account_id, config_set_id, service_id, clone_type)
      redis_key = im_sdk_clone_base_key(account_id, config_set_id, service_id)
      BaseRedis.add_to_hash(redis_key, "LAST_ACTIVITY_TIME_#{clone_type.upcase}", Time.current.to_i)
      BaseRedis.set_expiry(redis_key, EXPIRY_TIME)
    end

    # Get last activity time
    def get_last_activity_time(account_id, config_set_id, service_id, clone_type)
      key = im_sdk_clone_base_key(account_id, config_set_id, service_id)
      last_activity = BaseRedis.get_value_from_hash_key(key, "LAST_ACTIVITY_TIME_#{clone_type.upcase}")
      last_activity.to_i
    end

    # Update total config count
    def update_redis_total_data_count(account_id, config_set_id, service_id, count)
      redis_key = im_sdk_clone_base_key(account_id, config_set_id, service_id)
      BaseRedis.add_to_hash(redis_key, 'DATA_COUNT', count)
      BaseRedis.set_expiry(redis_key, EXPIRY_TIME)
    end

    # Get total config count
    def get_total_data_published_count(account_id, config_set_id, service_id)
      key = im_sdk_clone_base_key(account_id, config_set_id, service_id)
      data_count = BaseRedis.get_value_from_hash_key(key, 'DATA_COUNT')
      data_count.to_i
    end
  end
end
