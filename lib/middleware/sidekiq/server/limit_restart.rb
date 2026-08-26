# frozen_string_literal: true
module Middleware
  module Sidekiq
    module Server
      class LimitRestart # To-do: Need to remove this class once Sidekiq-Pro is updated to version 5.2
        include Redis::RedisKeys
        include Redis::OthersRedis
        def call(worker, msg, queue)
          if (msg['restart_limit'] && limit_restart?(msg, worker)) || (msg['termination_period'] && older_job?(msg, worker))
            Rails.logger.info "In LimitRestart - #{worker} - #{msg} - #{queue} - #{Time.now.utc}"
            msg['args'].first['worker'] = worker.class.name
            worker.terminate_job(msg['args']) # Exception will be raised, so yield won't be invoked
          end
          yield
        end

        def older_job?(msg, worker)
          current_time = Time.zone.now.to_f
          enqueued_at = msg['enqueued_at'].to_f rescue current_time
          termination_period = msg['termination_period'].to_f
          return false if (current_time - enqueued_at) < termination_period
          Rails.logger.info "Account-ID:: #{msg['account_id']} : Job crossed the termination period - #{termination_period} | Worker: #{worker.class}"
          msg['args'] ||= [{}]
          msg['args'].first['exception'] = 'Job crossed the termination period'
          true
        end

        def limit_restart?(msg, worker)
          limit = msg['restart_limit'].to_i
          abort_restart = false
          redis_key = initialize_redis_key(:limit_sidekiq_restart, worker.jid)
          current_restart = restart_count(get_others_redis_key(redis_key))
          if current_restart > limit
            abort_restart = true
            Rails.logger.info("[#{worker.jid}] #{DateTime.now} Restart exceeded limit - restart count : #{current_restart} | Worker: #{worker.class}")
            remove_others_redis_key(redis_key)
            msg['args'] ||= [{}]
            msg['args'].first['exception'] = 'Restart exceeded limit'
          else
            Rails.logger.info("[#{worker.jid}] #{DateTime.now} Restart count : #{current_restart} | Worker: #{worker.class}")
            upadte_redis_key(redis_key, current_restart)
          end
          abort_restart
        end

        private

        def initialize_redis_key(key1, key2)
          Redis::RedisKeys.multi_key(key1, Account.current&.id, key2)
        end

        def restart_count(redis_value)
          return 0 if redis_value.blank?
          redis_value.to_i
        end

        def upadte_redis_key(key, current_restart)
          set_others_redis_key(key, "#{current_restart.to_i + 1}")
        end
      end
    end
  end
end
