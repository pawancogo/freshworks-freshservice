# frozen_string_literal: true

module TimeOff
  module Services
    class TimeOffAvailabilityUpdateService < ::ApplicationService
      attr_reader :type, :params

      def initialize(type:, params:)
        @type = type
        @params = params
      end

      def call
        update_time_off_availability
        result = { status: :ok }
      rescue => error
        log_exception(error)
        result = { status: :internal_server_error }
      ensure
        result
      end

      private

      def update_time_off_availability
        Sharding.admin_select_shard_of(params[:account_id]) do
          Account.fetch_by_id(params[:account_id])&.make_current
          TimeOff::Public::UpdateAvailability.call(
            time_off_id: params[:id].to_i,
            type: type,
            version: params[:version].to_i,
            account_id: params[:account_id]
          )
        end
      end

      def log_exception(error)
        AgentAvailability::Logger.error(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: "Error while updating time off availability for account: #{params[:account_id]}, time_off_id: #{params[:id]}, type: #{type}",
          exception: error
        )
      end
    end
  end
end
