# frozen_string_literal: true
# Redis based check for account feature can be moved here.
# Just add key in FEATURES_IN_REDIS

module FeatureRedis
  FEATURES_IN_REDIS = [:support_v2, :csp]

  FEATURES_IN_REDIS.each do |feature_name|
    define_method("enable_#{feature_name}") do
      BaseRedis.set_key(key(feature_name), Time.now.to_i)
    end

    define_method("enable_#{feature_name}_with_expiry") do |time_in_seconds|
      BaseRedis.set_key_and_expiry(key(feature_name), Time.now.to_i, time_in_seconds)
    end

    define_method("disable_#{feature_name}") do
      BaseRedis.remove_key(key(feature_name))
    end

    define_method("#{feature_name}?") do
      BaseRedis.key_exists?(key(feature_name))
    end
  end

  private

  def key(feature_name)
    Redis::RedisKeys.key(feature_name, id)
  end
end
