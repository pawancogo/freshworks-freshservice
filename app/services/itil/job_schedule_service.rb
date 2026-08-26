# frozen_string_literal: true
module Itil
  module JobScheduleService
    def schedule_job(args)
      job_args = {
        method: 'enque_job',
        id: args[:id],
        scheduled_time: args[:scheduled_time],
        partition: KairosWrapper::LOW_RPM,
        webhook_params: { account_id: args[:account_id], to_invoke: args[:to_invoke] }
      }
      Rails.logger.info("Scheduling job with args: #{job_args}")
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, job_args)
      BaseRedis.set_key(job_key(args), true)
      BaseRedis.set_expiry(job_key(args), 72.hours)
    end

    def remove_job(args)
      job_scheduled = BaseRedis.key_exists?(job_key(args))
      return unless job_scheduled

      job_args = {
        method: 'deque_job',
        id: args[:id],
        partition: KairosWrapper::LOW_RPM,
        webhook_params: { account_id: args[:account_id], to_invoke: args[:to_invoke] }
      }
      Rails.logger.info("Removing scheduled job with args: #{job_args}")
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, job_args)
      BaseRedis.remove_key(job_key(args))
    end

    def job_key(args)
      Itil::RedisKeys::JOURNEY_SCHEDULED_JOB % { account_id: args[:account_id], entity_id: args[:id], type: args[:to_invoke] }
    end
  end
end
