# frozen_string_literal: true

class RemoveBusySetJobWorker < BaseWorker
  sidekiq_options queue: :remove_busy_set_job

  def perform(args)
    args.deep_symbolize_keys!
    jid = args[:jid]
    is_retry = args[:is_retry] || false

    Sidekiq::Workers.new.each do |process_id, _thread_id, work|
      next unless work['payload']['jid'] == jid

      queue_key = "queue:sq|#{process_id}|#{work['queue']}"
      redis_jobs = Sidekiq.redis { |conn| conn.lrange(queue_key, 0, -1) }

      handle_retry(args, is_retry) and return if redis_jobs.empty?

      return process_jobs(args, redis_jobs, process_id, queue_key)
    end
    send_job_not_found_to_slack(args, jid)
  end

  private

  def handle_retry(args, is_retry)
    if is_retry
      send_job_not_found_to_slack(args, args[:jid])
    else
      args[:is_retry] = true
      GlobalSidekiqWorker.enqueue_in(30.seconds, RemoveBusySetJobWorker, args)
    end
  end

  def process_jobs(args, redis_jobs, process_id, queue_key)
    redis_jobs.each do |job|
      parsed_job = JSON.parse(job) rescue nil
      next unless parsed_job && parsed_job['jid'] == args[:jid]

      remove_job_from_queue(queue_key, job)
      stop_sidekiq_process(process_id) if args[:kill_process]
      send_message_to_slack(args, "Job Removed from Busy Set Successfully. Jid: #{args[:jid]}")
      return
    end
  end

  def remove_job_from_queue(queue_key, job)
    Sidekiq.redis { |conn| conn.lrem(queue_key, 0, job) }
    Rails.logger.info("Job removed from busy set - queue_key: #{queue_key}, job: #{job}")
  end

  def stop_sidekiq_process(process_id)
    process = Sidekiq::Process.new('identity' => process_id)
    process.stop!
    Rails.logger.info("Stopped Sidekiq process - process_id: #{process_id}")
  end

  def send_message_to_slack(args, message)
    Rails.logger.info(message)
    payload = { ts: args[:ts], message: message, slack_user: args[:slack_user], channel: args[:channel]}
    Fdadmin::ApiCallsToFreshopsAdmin.make_api_request_to_freshops_admin(:post, payload, '/slack_oncall/send_message_to_thread')
  end

  def send_job_not_found_to_slack(args, jid)
    send_message_to_slack(args, "The job could not be removed as it was not found with the given jid: #{jid}. Please verify if the job is in the busy set and ensure the details are correct.")
  end
end
