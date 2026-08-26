config = YAML::load_file(File.join(Rails.root, 'config', 'sidekiq.yml'))[Rails.env]

$sq_redis_config = { 
  url: "redis://#{config['host']}:#{config['port']}", 
  network_timeout: SIDEKIQ_CLIENT_CONFIG[:timeout], 
  namespace: config["namespace"] 
}
$sq_redis_config.merge!({password: config["password"]}) unless (Rails.env.development? || Rails.env.test?)
BALANCED_QUEUES = SIDEKIQ_CLIENT_CONFIG[:balanced_queues]

SIDEKIQ_CLASSIFICATION = YAML.load_file(Rails.root.join('config', 'sidekiq_classification.yml')).symbolize_keys

BG_JOBS_CONFIG = YAML.load_file(Rails.root.join('config/bg_alert_config.yml'))

SIDEKIQ_CLASSIFICATION_MAPPING = SIDEKIQ_CLASSIFICATION[:classification].inject({}) do |q_h, queue|
  queue.last.each do |q|
    q_h[q] = queue.first
  end
  q_h
end
require 'prometheus_exporter'
require Rails.root.join('lib/middleware/sidekiq/client/belongs_to_account')
require 'prometheus_exporter/instrumentation/sidekiq_client'
require Rails.root.join('lib/middleware/sidekiq/client/belongs_to_user')
require Rails.root.join('lib/middleware/sidekiq/client/workflow_trigger_context')
require Rails.root.join('lib/middleware/sidekiq/client/payload_size')
require Rails.root.join('lib/middleware/sidekiq/client/payload_to_s3')
require Rails.root.join('lib/middleware/sidekiq/client/push_to_sqs')
require Rails.root.join('lib/redis/others_redis')
require Rails.root.join('lib/sidekiq/custom_job_logger')
require Rails.root.join('lib/middleware/sidekiq/server/payload_from_s3')
require Rails.root.join('lib/redis/redis_keys')
require Rails.root.join('lib/middleware/sidekiq/server/before_perform')
require Rails.root.join('lib/middleware/sidekiq/server/belongs_to_account')
require Rails.root.join('lib/middleware/sidekiq/server/workflow_trigger_context')
require Rails.root.join('lib/middleware/sidekiq/server/limit_restart')
Sidekiq.configure_client do |config|
  config.redis = $sq_redis_config
  config.client_middleware do |chain|
    chain.add Middleware::Sidekiq::Client::BelongsToAccount
    chain.add PrometheusExporter::Instrumentation::SidekiqClient unless EnvHelper.skip_prometheus? # Keep this Middleware after changing the queue name(currently we are changing in BelongsToAccount) then only the queue name will be properly in enqueued jobs metrics.
    chain.add Middleware::Sidekiq::Client::BelongsToUser
    chain.add Middleware::Sidekiq::Client::WorkflowTriggerContext
    chain.add Middleware::Sidekiq::Client::PayloadSize
    chain.add Middleware::Sidekiq::Client::PayloadToS3
    chain.add Middleware::Sidekiq::Client::PushToSqs
  end
end

Sidekiq.configure_server do |config|
  # ActiveRecord::Base.logger = Logger.new(STDOUT)
  # Sidekiq::Logging.logger = ActiveRecord::Base.logger
  # Sidekiq::Logging.logger.level = ActiveRecord::Base.logger.level

  # This reports stats per job like latency, process time, jobs in queue, jobs in dead set
  config.on(:startup) {
    begin
      worker_id = ENV['WORKER_ID']
      # Verify Redis connection is working
      Sidekiq.redis(&:ping)
      # Create sidekiq directory in tmp and write startup file
      sidekiq_dir = Rails.root.join('tmp/sidekiq')
      FileUtils.mkdir_p(sidekiq_dir)
      FileUtils.touch(File.join(sidekiq_dir, "sidekiq_started_#{worker_id}.txt"))
      # Prometheus metrics initialization (only if not skipped)
      PrometheusExporter::Instrumentation::Process.start type: 'sidekiq' unless EnvHelper.skip_prometheus?
    rescue => e
      Rails.logger.error "Sidekiq server startup failed: #{e.message}"
      raise e
    end
  }

  config.on(:shutdown) do
    $prom_client.send_json(type: "custom", pid: "#{::Process.pid}", metric: "sidekiq_lifecylce_shutdown_total")
  end unless EnvHelper.skip_prometheus?

  at_exit do
    PrometheusExporter::Client.default.stop(wait_timeout_seconds: 10) unless EnvHelper.skip_prometheus?
  end

  config.logger.level = ENV["LOGGING_LEVEL"] ? ENV["LOGGING_LEVEL"].to_sym : :info
  # https://github.com/mperham/sidekiq/issues/3734 The default average scheduled interval is changed from 15 to 5.
  # Hence we are overriding here to change back to 15.
  config.average_scheduled_poll_interval = 15
  config.redis = $sq_redis_config
  config.super_fetch!

  # This custom job logger is to override the default sidekiq jobs logger to avoid logging extra info for each job
  # Sidekiq::Middleware::Server::Logging is removed in sidekiq 5.x
  config.options[:job_logger] = Sidekiq::CustomJobLogger unless (Sidekiq.redis {|conn| conn.get(:DEBUG)} rescue false)
  
  #https://forums.aws.amazon.com/thread.jspa?messageID=290781#290781
  #Making AWS as thread safe
  # don't log default sidekiq events unless we want it to
  Aws.eager_autoload!
  config.server_middleware do |chain|
    chain.add PrometheusExporter::Instrumentation::Sidekiq unless EnvHelper.skip_prometheus?
    chain.remove ActsAsTenant::Sidekiq::Server
    chain.add Middleware::Sidekiq::Server::PayloadFromS3
    chain.add Middleware::Sidekiq::Server::BeforePerform
    chain.add Middleware::Sidekiq::Server::BelongsToAccount
    chain.add ActsAsTenant::Sidekiq::Server
    chain.add Middleware::Sidekiq::Server::WorkflowTriggerContext
    chain.add Middleware::Sidekiq::Server::LimitRestart # To-do: Need to remove this once Sidekiq-Pro is updated to version 5.2
  end
  # sidekiq server can also enqueue jobs - hence need to configure client middlewares twice
  config.client_middleware do |chain|
    chain.remove ActsAsTenant::Sidekiq::Client
    chain.add Middleware::Sidekiq::Client::BelongsToAccount
    chain.add PrometheusExporter::Instrumentation::SidekiqClient unless EnvHelper.skip_prometheus? # Keep this Middleware after changing the queue name(currently we are changing in BelongsToAccount) then only the queue name will be properly in enqueued jobs metrics.
    chain.add Middleware::Sidekiq::Client::BelongsToUser
    chain.add Middleware::Sidekiq::Client::WorkflowTriggerContext
    chain.add Middleware::Sidekiq::Client::PayloadSize
    chain.add Middleware::Sidekiq::Client::PayloadToS3
  end
end

Sidekiq.options[:dead_max_jobs] = config["dead_max_jobs"]
Sidekiq.options[:dead_timeout_in_seconds] = config["dead_timeout_in_seconds"]

Sidekiq::Client.reliable_push!
Rails.logger.info 'ReliablePush activated'

module Sidekiq
  module ReliableClient
    def save_locally(payloads, exception)
      shoryuken_scaled = MemoizeUntil.hour(:is_shoryuken_scaled) do
        BaseRedis.key_exists?(Redis::RedisKeys::IS_SHORYUKEN_SCALED)
      end

      unless shoryuken_scaled
        Fdadmin::ApiCallsToFreshopsAdmin.scale_up_shoryuken_workers
        MemoizeUntil.clear_now_for(:hour, :is_shoryuken_scaled)
        BaseRedis.set_key(Redis::RedisKeys::IS_SHORYUKEN_SCALED, 1)
      end

      ::Rails.logger.error "[ReliablePush] Enqueueing job to shoryuken due to #{exception.class}: #{exception.message}, Payload info: #{payloads.map { |x| "JID:#{x['jid'.freeze]} A:#{x['account_id'.freeze]} C:#{x['class'.freeze]}" }.inspect}"
      Shoryuken::LoadBalancedWorker.enqueue(payloads[0])
    end
  end
end

# This worker will use Account.current
class SidekiqWorker
  @belongs_to_account = true
  CLASS_MAPPING = {
    sidekiq_worker: 0,
    global_sidekiq_worker: 1,
    load_balanced_sidekiq_worker: 2
  }
  @enqueueing_class = CLASS_MAPPING[:sidekiq_worker]
  BATCH_SIZE = 100 # Maximum number of jobs to push in a single batch

  # class - Worker class to be enqueued
  # params must always be an hash of args to be passed to the worker
  def self.enqueue(class_name, params, at = nil)
    args = {}
    args['args'] = Array.wrap(params)
    move_account_id_to_msg(args, params)
    set_job_attributes(args, class_name, at)
    args['queue'] = args['args'].first[:set_queue] if args['args'].first[:set_queue]
    jid = Sidekiq::Client.push(args)
    FsLogger.sidekiq_nq("wkr=#{args['class']},q=#{args['ori_que'] || args['queue']},sq=#{args['queue']},a=#{args['account_id']},j=#{jid},uid=#{args['uuid']},et=#{args['enqueued_at']},sz=#{args['sz']},s=#{ActiveRecord::Base.current_shard_selection.shard.to_s}")
    jid ? jid : args['jid']
  end

  def self.set_job_attributes(args, class_name, at)
    args['class'] = class_name
    args['belongs_to_account'] = @belongs_to_account
    args['portal_id'] = Portal.current.id if @belongs_to_account && Portal.current
    args['uuid'] = Thread.current[:message_uuid]
    # add key only if timestamp is present, adding at_0 because "at" is deleted before enqueue in sidekiq.
    # at_0 is required in case of shoryuken worker to identify scheduled set jobs
    args['at'] = args['at_0'] = at if at
    args['enqueueing_class'] = @enqueueing_class
  end

  # NOTE: inspired from Sidekiq's perform_in method
  # The scheduled jobs will be RE-ENQUEUED at the time of execution
  # passing through all client middlewares again.
  # +interval+ must be a timestamp, numeric or something that acts
  #   numeric (like an activesupport time interval).
  def self.enqueue_in(interval, class_name, params)
    int = interval.to_f
    now = Time.now.to_f
    ts = (int < 1_000_000_000 ? now + int : int)

    # Optimization to enqueue something now that is scheduled to go out now or in the past
    ts = nil if ts <= now

    enqueue(class_name, params, ts)
  end
  
  class << self
    alias_method :enqueue_at, :enqueue_in
  end

  # Enqueues multiple jobs in bulk
  # Jobs are processed in batches to avoid overwhelming Redis with large payloads
  # @param class_name [Class] Worker class to be enqueued
  # @param jobs_params [Array<Hash>] Array of parameter hashes for each job
  # @return [Array<String>] Array of job IDs
  def self.push_bulk(class_name, jobs_params, at = nil)
    return [] if jobs_params.blank?
    all_job_ids = []
    jobs_params.each_slice(BATCH_SIZE) do |batch|
      bulk_args = { 'args' => batch.map { |params| [params] } }
      account_id = batch.first[:account_id]
      set_job_attributes(bulk_args, class_name, at)
      bulk_args['account_id'] = account_id
      job_ids = Sidekiq::Client.push_bulk(bulk_args)
      job_ids.each do |jid|
        FsLogger.sidekiq_nq("wkr=#{bulk_args['class']},q=#{bulk_args['ori_que'] || bulk_args['queue']},sq=#{bulk_args['queue']},a=#{account_id},j=#{jid},uid=#{bulk_args['uuid']},et=#{bulk_args['enqueued_at']},sz=#{bulk_args['sz']},s=#{ActiveRecord::Base.current_shard_selection.shard.to_s},bulk=true")
      end
      all_job_ids.concat(job_ids)
    end
    all_job_ids
  end

  def self.remove_delayed(meth=:detect)
    scheduled_set = Sidekiq::ScheduledSet.new
    Array.wrap(scheduled_set.send(meth) {|job|
      args = job.args.first.symbolize_keys
      yield(job.klass, fetch_account_from_meta(job), args)
    }).each(&:delete)
  end

  private
    def self.move_account_id_to_msg(args, params)
      args['account_id'] = params.delete(:account_id)
    end

    def self.fetch_account_from_meta(job)
      job.item["account_id"]
    end
end

# Will not try to set Account.current
class GlobalSidekiqWorker < SidekiqWorker
  @belongs_to_account = false
  @enqueueing_class = CLASS_MAPPING[:global_sidekiq_worker]

  private
    def self.move_account_id_to_msg(args, params)
      #Skipping shard for global sidekiq
      params["skip_shard"] = true
    end

    def self.fetch_account_from_meta(job)
      job.args[0]["account_id"]
    end
end
Rails.application.reloader.to_prepare do
class LoadBalancedSidekiqWorker < SidekiqWorker
  @belongs_to_account = true
  @enqueueing_class = CLASS_MAPPING[:load_balanced_sidekiq_worker]

  QUEUE_VS_BALANCED_QUEUE = BALANCED_QUEUES.each_with_object({}) do |queue, queue_hash|
    queue_hash[queue.to_sym] = {
      trial: "#{queue}_trial",
      free: "#{queue}_free",
      active: SubscriptionPlan::SUBSCRIPTION_PLAN_ID_VS_QUEUE_TYPE.each_with_object({}) do |(id, type), active_hash|
        active_hash[id] = "#{queue}_#{type}"
      end,
      default: "#{queue}_trial"
    }
  end.deep_freeze

  def self.set_job_attributes(args, class_name, at)
    args['queue'] = self.balanced_queue_name(class_name.sidekiq_options['queue'])
    super(args, class_name, at)
  end

  def self.balanced_queue_name(queue)
    subscription = Account.current.subscription_from_cache
    raise NotImplementedError unless QUEUE_VS_BALANCED_QUEUE.key?(queue)
    if subscription.trial?
      QUEUE_VS_BALANCED_QUEUE[queue][:trial]
    elsif subscription.free?
      QUEUE_VS_BALANCED_QUEUE[queue][:free]
    elsif subscription.active? && \
      QUEUE_VS_BALANCED_QUEUE[queue][:active].key?(subscription.subscription_plan_id)
        QUEUE_VS_BALANCED_QUEUE[queue][:active][subscription.subscription_plan_id]
    else
      QUEUE_VS_BALANCED_QUEUE[queue][:default]
    end
  end

end
end
