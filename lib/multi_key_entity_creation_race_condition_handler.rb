# frozen_string_literal: true

# Utility class for handling race conditions during entity creation with custom multi-key Redis patterns.
# This class handles scenarios where EntityCreationRaceConditionHandler cannot be used because
# custom scoping is required (beyond just account_id).
#
# EntityCreationRaceConditionHandler covers:
# - Account-scoped limits using Redis::RedisKeys.key(symbol, account_id)
# - Standard cases where limits are per account
#
# This class covers:
# - Communication-specific limits (e.g., max transcripts per communication)
# - Any scenario requiring multi-key Redis patterns with custom scoping
#
# Example usage:
#   handler = MultiKeyEntityCreationRaceConditionHandler.new(
#     redis_key_symbol: :zoom_transcript_creation_in_process_count,
#     custom_key_values: [communication_id]
#   )
#
#   limit_reached = handler.creation_allowed?(max_limit, current_count)
#   # ... create entity ...
#   handler.decrease_counter # cleanup on success/failure
class MultiKeyEntityCreationRaceConditionHandler
  attr_reader :redis_key_symbol, :custom_key_values, :full_redis_key

  # Initialize the handler with custom key configuration
  #
  # @param redis_key_symbol [Symbol] Key symbol that must exist in Redis::RedisKeys::KEY_HASH
  # @param custom_key_values [Array] Additional values to append to the Redis key
  #                                 First value will use multi_key, additional values will be appended with ':'
  def initialize(redis_key_symbol:, custom_key_values:)
    @redis_key_symbol = redis_key_symbol
    @custom_key_values = Array(custom_key_values)

    validate_redis_key_exists!
    @full_redis_key = build_redis_key
  end

  # Check if entity creation is allowed within the specified limit
  # Uses the same race condition protection logic as EntityCreationRaceConditionHandler
  #
  # @param max_limit [Integer] Maximum number of entities allowed
  # @param current_count [Integer] Current count of entities from database
  # @return [Boolean] true if limit is reached (creation should be blocked), false if creation is allowed
  def creation_allowed?(max_limit, current_count)
    limit_reached = true
    current_redis_value = BaseRedis.get_key(full_redis_key).to_i

    Rails.logger.info("[MultiKeyRaceConditionHandler] Checking limit - redis_key: #{full_redis_key}, current_count: #{current_count}, current_redis_value: #{current_redis_value}, max_limit: #{max_limit}")

    if max_limit - (current_count + current_redis_value) > 0
      redis_value = BaseRedis.incr_key(full_redis_key)
      BaseRedis.set_expiry(full_redis_key, 60) # Same 60-second expiry as original handler
      limit_reached = false

      Rails.logger.info("[MultiKeyRaceConditionHandler] Incremented Redis counter - new_redis_value: #{redis_value}")

      if (redis_value + current_count) > max_limit
        BaseRedis.decr_key(full_redis_key)
        log_revert_increment(current_count, redis_value)
        limit_reached = true
        Rails.logger.info("[MultiKeyRaceConditionHandler] Limit exceeded, reverted increment - final_decision: BLOCKED")
      else
        Rails.logger.info("[MultiKeyRaceConditionHandler] Limit check passed - final_decision: ALLOWED")
      end
    else
      Rails.logger.info("[MultiKeyRaceConditionHandler] Pre-check failed, not incrementing - final_decision: BLOCKED")
    end

    limit_reached
  end

  # Decrease the Redis counter after successful entity creation or on error cleanup
  # Should be called in both success and failure scenarios to maintain counter accuracy
  def decrease_counter
    if BaseRedis.key_exists?(full_redis_key)
      BaseRedis.decr_key(full_redis_key)
    else
      Rails.logger.info("[MultiKeyRaceConditionHandler] Redis key does not exist for decrement - redis_key: #{full_redis_key}")
    end
  end

  # Get the full Redis key for debugging/logging purposes
  def redis_key
    full_redis_key
  end

  private

  # Build the full Redis key using the appropriate Redis::RedisKeys method
  def build_redis_key
    case custom_key_values.length
    when 0
      # No custom values - use EntityCreationRaceConditionHandler instead for this case
      raise ArgumentError, 'Use EntityCreationRaceConditionHandler for account-only scoping instead'
    when 1
      # Single custom value, use multi_key with account_id and custom value
      Redis::RedisKeys.multi_key(redis_key_symbol, Account.current.id, custom_key_values[0])
    else
      # Multiple custom values, build manually
      base_key = Redis::RedisKeys.multi_key(redis_key_symbol, Account.current.id, custom_key_values[0])
      additional_values = custom_key_values[1..-1].join(':')
      "#{base_key}:#{additional_values}"
    end
  end

  # Validate that the redis_key_symbol exists in the KEY_HASH
  def validate_redis_key_exists!
    return if Redis::RedisKeys::KEY_HASH.key?(redis_key_symbol)

    raise StandardError.new("UnimplementedCacheKey: #{redis_key_symbol} not found in Redis::RedisKeys::KEY_HASH")

  end

  # Log the revert increment with context information
  def log_revert_increment(current_count, redis_value)
    custom_key_info = "custom_keys: #{custom_key_values.join(',')}"
    Rails.logger.tagged("REVERT-MULTIKEY-RACE-CONDITION-INCREMENT-#{Account.current.id}") do
      Rails.logger.info("redis_key: #{redis_key_symbol} :: #{custom_key_info} :: current_count: #{current_count} :: redis_value: #{redis_value}")
    end
  end
end
