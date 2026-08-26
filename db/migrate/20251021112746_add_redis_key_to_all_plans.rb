class AddRedisKeyToAllPlans < ActiveRecord::Migration[6.1]
  shard :none
  # This migration updates the Redis keys for all plans currently utilizing overriding limits with itam limits
  def self.up
    begin
      SubscriptionPlan::PLAN_MIN_API_LIMITS.each do |plan_id, limit_hash|
        plan_key_name = Redis::RedisKeys.key(:plan_api_min_limit, plan_id)

        # Do not set the key if it already exists
        next if BaseRedis::RateLimit.get_full_hash(plan_key_name).blank?
        
        BaseRedis::RateLimit.add_to_hash plan_key_name, :itam_limit, limit_hash[:itam_limit]
      end
    rescue => e
      Rails.logger.error "Exception Occurred when creating API Limit for all plans: #\{e.message\}\\n#\{e.backtrace\}"
    end
  end

  def self.down
    begin
    SubscriptionPlan::PLAN_MIN_API_LIMITS.each do |plan_id, limit_hash|
      plan_key_name = Redis::RedisKeys.key(:plan_api_min_limit, plan_id)
      
      # Do not remove the key if it doesn't exist
      next if BaseRedis::RateLimit.get_full_hash(plan_key_name).blank?

      BaseRedis::RateLimit.hdel plan_key_name, :itam_limit
    end
    rescue => e
      Rails.logger.error "Exception Occurred when removing API Limit for all plans: #\{e.message\}\\n#\{e.backtrace\}"
    end
  end
end