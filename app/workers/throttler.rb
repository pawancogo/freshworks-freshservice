class Throttler < BaseWorker
  include Redis::RedisKeys
  include Redis::OthersRedis
  include Va::Webhook::ThrottlerUtil

  sidekiq_options queue: :throttler

  def perform throttler_args
    begin
      key             = throttler_args[:key]
      count           = get_others_redis_key(key).to_i
      expires_after   = get_others_redis_expiry(key)
      retry_after     = throttler_args[:retry_after].to_i
      retry_attempt   = throttler_args[:retry_after].present?
      limit_exceeded  = count >= throttler_args[:limit]
      node_id         = throttler_args.dig(:args, 'node_id').to_i
      Rails.logger.info "Key: #{key}, Count: #{count}, Ttl: #{expires_after} Account ID: #{Account.current.id} Node ID: #{node_id}"

      if limit_exceeded || retry_attempt
        if retry_attempt
          failure_count = increment_others_redis(failure_count_key(node_id)).to_i
          if failure_count && failure_count > WEBHOOK_ERROR_LIMIT
            Rails.logger.info "WEBHOOK: FAILED. Skipping webhook execution for node: #{node_id} belonging to account: #{Account.current.id}. Failure Count: #{failure_count}"
            return
          end
          set_others_redis_expiry(failure_count_key(node_id), WEBHOOK_FAILURE_EXPIRY) if get_others_redis_expiry(failure_count_key(node_id)) == -1
        end
        schedule_after  = limit_exceeded ? 
                          (expires_after > retry_after ? expires_after : retry_after) : retry_after
        throttler_args[:retry_after] = nil
        Rails.logger.info "Scheduling in #{schedule_after} seconds, Conditions: #{limit_exceeded}, #{retry_attempt},  Account ID: #{Account.current.id}, Node ID: #{node_id}"
        if Account.current.webhook_jobs_trigger?
          throttler_args[:account_id] = Account.current.id
          KairosWrapper.enque_job(kairos_job_params(throttler_args, schedule_after))
        else
          SidekiqWorker.enqueue_in(schedule_after, Throttler, throttler_args)
        end
      else
        args                   = throttler_args[:args]
        args[:current_user_id] = throttler_args[:current_user_id]
        args[:key]             = key
        worker                 = throttler_args[:worker].constantize
        count = increment_others_redis(key)
        if expires_after == -1
          set_others_redis_expiry key, throttler_args[:expire_after] 
          Rails.logger.info "Expiry set in #{throttler_args[:expire_after]} seconds for Account ID: #{Account.current.id} Node ID: #{node_id}"
        end
        Rails.logger.info "Enqueueing #{worker} NewCount: #{count} Account ID: #{Account.current.id} Node ID: #{node_id}"
        SidekiqWorker.enqueue(worker, args) #unless Rails.env.test?
      end
    rescue => e
      NewRelic::Agent.notice_error(e, throttler_args)
    end
  end

  def kairos_job_params(throttler_args, schedule_after)
    {
      id: Time.now.strftime('%d%m%Y'),
      job_id: jid,
      scheduled_time: (Time.now + schedule_after).utc.iso8601,
      sqs: {
        queue_url: $webhook_job_sqs.safe_send(:queue_url)
      },
      partition: KairosWrapper::HIGH_RPM,
      job_data: throttler_args
    }
  end
end