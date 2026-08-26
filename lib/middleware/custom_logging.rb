# frozen_string_literal: true

module Middleware
  class CustomLogging
    def initialize(app)
      @app = app
    end

    def call(env)
      debug_enabled = debug_logging
      if debug_enabled
        Rails.logger.level = Logger::DEBUG
      end

      @app.call(env)
    ensure
      Rails.logger.level = Logger::INFO if debug_enabled
    end

    private
    # to enable logging in debug mode set the below mentioned redis key with expiry
    # $redis_others.set(Redis::RedisKeys::DEBUG_LOGGING, 1)
    # $redis_others.expire(key, 24 * 60 * 60) - expires in a day
    def debug_logging
      MemoizeUntil.hour(:debug_logging) {
        $redis_others.get(Redis::RedisKeys::DEBUG_LOGGING)
      }
    end
  end
end
