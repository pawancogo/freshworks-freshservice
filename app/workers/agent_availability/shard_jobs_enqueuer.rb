# frozen_string_literal: true
module AgentAvailability
  class ShardJobsEnqueuer < BaseWorker
    sidekiq_options queue: :toggle_agent_availability, retry: 1

    def perform(args)
      begin
        log_job_start
        ::AgentAvailability::ShardJobsEnqueueHandler.new().call
      rescue => error
        log_exception(error)
        raise error
      end
    end

    private

    def log_job_start
      AgentAvailability::Logger.info(
        tag: 'AGENT-AVAILABILITY-JOB',
        message: "Job enqueued at #{Time.zone.now}"
      )
    end

    def log_exception(error)
      AgentAvailability::Logger.error(
        tag: 'AVAILABILITY-UPDATE-JOBS-FAILURE',
        message: 'Failed to enqueue agent availability jobs for shards',
        exception: error
      )
    end
  end
end
