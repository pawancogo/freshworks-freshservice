# frozen_string_literal: true

module Middleware
  module Sidekiq
    module Client
      class PushToSqs
        def call(worker, msg, queue, redis_pool)
          if BaseRedis.key_exists?(Redis::RedisKeys::SIDEKIQ_REDIS_CIRCUIT_BREAKER) || ::SidekiqBlacklist.shoryuken_enabled?(msg['ori_que'], msg['queue'])
            Rails.logger.info "Pushing Sidekiq Jobs to SQS - wkr: #{msg['class']}, jid: #{msg['jid']}"
            ::Shoryuken::LoadBalancedWorker.enqueue(msg)
            return
          else
            yield
          end
        end
      end
    end
  end
end
