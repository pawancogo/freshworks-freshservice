# frozen_string_literal: true

# Utility class for handling race conditions during an entity creation.
# For example, the number of Workspaces that can be created is 25. Assume the current workspaces count is 20 and N number of concurrent requests are received for workspace creation.
# In each of the requests the redis key will be incremented. As redis incr operation is thread safe, each call to increment will see the latest incremented value
# Sum up redis value with current available workspaces count. If it is above the limit, the creation fails, else the creation succeeds.
class EntityCreationRaceConditionHandler
  # current_count - Current count of Entity
  # max_limit - Max limit allowed for an Entity
  # redis_key - Redis key should be created for each and every Entity if the following class is used for handling race condition
  def self.creation_allowed?(max_limit, current_count, redis_key)
    limit_reached = true
    if max_limit - (current_count + BaseRedis.get_key(addition_in_process_key(redis_key)).to_i) > 0
      key = addition_in_process_key(redis_key)
      redis_value = BaseRedis.incr_key(key)
      BaseRedis.set_expiry(key, 60)
      limit_reached = false
      if (redis_value + current_count) > max_limit
        BaseRedis.decr_key(key)
        Rails.logger.tagged("REVERT-ADDITION-IN-PROCESS-REDIS-INCREMENT-#{Account.current.id}") { Rails.logger.info("total count: #{current_count} :: redis_value: #{redis_value}") }
        limit_reached = true
      end
    end
    limit_reached
  end

  # The following method should be called to decrease the value which was incremented on successful creation
  def self.decrease_addition_in_process_key(redis_key)
    key = Redis::RedisKeys.key(redis_key, Account.current.id)
    BaseRedis.decr_key(key) if BaseRedis.key_exists?(key)
  end

  def self.addition_in_process_key(redis_key)
    Redis::RedisKeys.key(redis_key, Account.current.id)
  end
end
