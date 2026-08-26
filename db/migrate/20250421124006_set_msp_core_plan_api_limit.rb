class SetMspCorePlanApiLimit < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    begin
      SubscriptionPlan::PLAN_MIN_API_LIMITS.slice(:"16").each do |plan|
        plan_key_name = Redis::RedisKeys.key(:plan_api_min_limit, plan.first)
        limit_hash = plan.last
        limit_hash.each do |lim|
          BaseRedis::RateLimit.add_to_hash plan_key_name, lim.first, lim.last
        end
      end
    rescue => e
      Rails.logger.error "Exception Occurred when creating API Limit for MSP core plan: #{e.message}\n#{e.backtrace}"
    end
  end

  def self.down
    begin
    SubscriptionPlan::PLAN_MIN_API_LIMITS.slice(:"16").each do |plan|
      plan_key_name = Redis::RedisKeys.key(:plan_api_min_limit, plan.first)
      BaseRedis::RateLimit.remove_key plan_key_name
    end
    rescue => e
      Rails.logger.error "Exception Occurred when creating API Limit for MSP core plan: #{e.message}\n#{e.backtrace}"
    end
  end
end
