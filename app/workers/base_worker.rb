# frozen_string_literal: true

class BaseWorker

  include Sidekiq::Worker
  # specific options can be overridden in the child classes.
  sidekiq_options queue: :default, retry: 0, backtrace: 10

  sidekiq_retries_exhausted do |job, exception|
    sidekiq_retry_handler job, exception
  end

  def terminate_job(args = {})
    exception = args.first['exception'] rescue 'Exception occured'
    Rails.logger.error("Job terminated for wkr=#{args.first['worker']} due to restart limit crossed or Older job - #{exception}")
    raise Exception.new(exception) # moving the job to Dead set with status: 500 for retry if required
  end

  protected
    def execute_on_db(db_name = :run_on_replica)
      Sharding.public_send(db_name) do
        yield
      end
    end

    def set_current_user(args)
      user_id = args[:current_user_id]
      if user_id
        User.reset_current_user
        user = Account.current.users.find_by(id: user_id)
        if user
          user.make_current
          TimeZone.set_time_zone
        end
      end
    end

    def set_current_ws(args)
      ws_id = args[:workspace_id]
      Account.current.workspaces_from_cache_by_display_ids[ws_id.to_i].make_current if ws_id.present?
    end

    def empty_queue?(queue_name)
      Sidekiq::Queue.new(queue_name).size === 0
    end

    def around_admin_shard_of(account_id)
      Sharding.admin_select_shard_of(account_id) do
        account = Account.fetch_by_id(account_id)
        account.make_current
        ActsAsTenant.current_tenant = account
        yield(account)
      end
    end

    def fetch_redis_key(key_name)
      Redis::RedisKeys.multi_key(key_name, Account.current.id, Workspace.current.id)
    end

    def self.check_remove_list(job)
      if BG_JOBS_CONFIG['sidekiq']['remove_list'].include?(job['error_class'])
        job['dead'] = false
      end
    end

    def self.notify_on_retries_exhausted(subject, content)
      CustomMailer.post({
        subject: subject,
        content: content,
        to: Helpdesk::EMAIL[:alert_portal]
      }).deliver_custom
    end

    def self.check_dead_set(job)
      return unless Sidekiq::DeadSet.new.size >= (Sidekiq::DeadSet.max_jobs - 1)
      # push to dead set sqs on limit reach
      sqs_dead_set_client = SidekiqBlacklist.get_sqs_dead_set_client
      sqs_dead_set_client.send_message(message_body: job)
      RequestStore.store[:send_to_dead] = false # Skip sending to dead on sqs push
    end

    def self.log_details(msg) 
      newrelic_begin_rescue {
        msg['response_time'] = msg['start_time'].nil? ? 0 : (Time.now - msg['start_time'].to_time).round(2)
        options = {}
        options[:status] = 500
        Sidekiq::JobLogWriter.log_details(msg: msg, params: {}, options: options)
      }
    end

    def self.sidekiq_retry_handler(job, _exception)
      # SQS backup now happens for all queues if dead limit is reached
      check_dead_set(job)
      job['dead'] = RequestStore.store[:send_to_dead] unless RequestStore.read(:send_to_dead).nil?
      log_details(job)
      check_remove_list(job)
    end
end