# frozen_string_literal: true
module BusinessHour
  class UpdateAgentsAvailability < BaseWorker
    sidekiq_options queue: :agent_availability_update, retry: 1

    def perform(args)
      AgentsAvailabilityUpdater.new(business_calendar_id: args[:business_calendar_id]).call
    rescue => e
      Rails.logger.tagged('AGENT-AVAILABILITY-UPDATE') { Rails.logger.error("Error while updating availability of agents for account: #{Account.current.id} for calendar: #{args[:business_calendar_id]} - Message: #{e.message} - Backtrace: #{e.backtrace.join("\n")}") }
      raise e
    end
  end
end
