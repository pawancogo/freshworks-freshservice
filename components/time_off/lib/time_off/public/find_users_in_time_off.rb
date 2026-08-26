# frozen_string_literal: true
module TimeOff
  module Public
    class FindUsersInTimeOff < ::ApplicationService
      attr_reader :time

      def initialize(time: Time.zone.now)
        @time = time
      end

      def call
        TimeOff::Services::TimeOffAgentsFinder.call(time: time)
      rescue => error
        log_exception(error)
        []
      end

      private

      def log_exception(error)
        AgentAvailability::Logger.error(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: "Error in FIND_USERS_IN_TIME_OFF service",
          exception: error
        )
      end
    end
  end
end
