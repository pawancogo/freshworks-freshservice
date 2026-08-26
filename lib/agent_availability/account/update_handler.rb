# frozen_string_literal: true
module AgentAvailability
  module Account
    class UpdateHandler
      attr_reader :business_calendar_ids, :availability_updater_class, :account

      def initialize(business_calendar_ids:, account: ::Account.current, availability_updater_class: BusinessHour::AgentsAvailabilityUpdater)
        @business_calendar_ids = business_calendar_ids
        @account = account
        @availability_updater_class = availability_updater_class
      end

      def call
        business_calendar_ids.each do |business_calendar_id|
          update_agents_availability(business_calendar_id)
        end
      end

      private

      def update_agents_availability(business_calendar_id)
        availability_updater_class.new(business_calendar_id: business_calendar_id).call
      rescue => error
        log_exception(error, business_calendar_id)
      end

      def log_exception(error, calendar_id)
        AgentAvailability::Logger.error(
          tag: 'AGENT-AVAILABILITY-UPDATE',
          message: "Error while updating availability of agents for account: #{account.id} for calendar: #{calendar_id}",
          exception: error
        )
      end
    end
  end
end
