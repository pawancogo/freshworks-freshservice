# frozen_string_literal: true
module AgentAvailability
  module Account
    class JobEnqueuer < BaseWorker
      sidekiq_options queue: :toggle_agent_availability, retry: 1

      def perform(args)
        log_job_params(args)
        AgentAvailability::Account::JobEnqueueHandler.new(args: args).call
      rescue => error
        log_exception(error)
        raise error
      end

      private

      def log_exception(error)
        AgentAvailability::Logger.error(
          tag: 'AVAILABILITY-UPDATE-JOBS-FAILURE',
          message: 'Error while enqueuing agent availability update jobs for accounts',
          exception: error
        )
      end

      def log_job_params(args)
        AgentAvailability::Logger.info(
          tag: 'AGENT-AVAILABILITY-PARAMS',
          message: "Agent availability account jobs enqueue params - #{args}"
        )
      end
    end
  end
end
