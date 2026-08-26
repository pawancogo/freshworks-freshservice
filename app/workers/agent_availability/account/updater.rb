# frozen_string_literal: true
module AgentAvailability
  module Account
    class Updater < BaseWorker
      sidekiq_options queue: :agent_availability_update, retry: 2

      def perform(args)
        log_job_params(args)
        AgentAvailability::Account::UpdateHandler.new(business_calendar_ids: args[:business_calendar_ids]).call
      rescue => error
        log_exception(error)
        raise error
      end

      private

      def log_exception(error)
        AgentAvailability::Logger.error(
          tag: 'AGENT-AVAILABILITY-UPDATE',
          message: "Error while updating agent availability for account - #{::Account.current.id}",
          exception: error
        )
      end

      def log_job_params(args)
        AgentAvailability::Logger.info(
          tag: 'AGENT-AVAILABILITY-PARAMS',
          message: "Agent availability update params - #{args}"
        )
      end
    end
  end
end
