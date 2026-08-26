# frozen_string_literal: true
module TimeOff
  module Public
    class UpdateAvailability < ::ApplicationService
      attr_reader :time_off_id, :type, :account_id, :version

      def initialize(time_off_id:, type:, version:, account_id: Account.current&.id, update_availability_validator_class: TimeOff::UpdateAvailabilityValidator)
        update_availability_validator_class.validate!(time_off_id: time_off_id, type: type, version: version)
        @time_off_id = time_off_id
        @type = type
        @account_id = account_id
        @version = version
      end

      def call
        update_availability
      rescue => error
        log_exception(error)
        nil
      end

      def update_availability
        TimeOff::Services::UpdateAvailability.call(time_off_id: time_off_id, type: type, version: version)
      end

      private

      def log_exception(error)
        AgentAvailability::Logger.error(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: "Error in Public::UpdateAvailability service",
          exception: error
        )
      end
    end
  end
end
