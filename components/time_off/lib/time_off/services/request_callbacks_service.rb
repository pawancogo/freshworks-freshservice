# frozen_string_literal: true
module TimeOff
  module Services
    class RequestCallbacksService
      def self.handle_after_commit(request, action)
        case action
        when :create, :update
          update_redis_key(request)
          schedule_jobs(request) unless request.past_time_off?
          update_user_availability(request) if request.started?
        when :destroy
          remove_redis_key(request)
        end
      rescue => error
        log_exception(error, action, request)
      end

      private

      def self.schedule_jobs(request)
        TimeOff::Services::ScheduleTimeOffInKairos.call(time_off: request, only_end: request.started?)
      end

      def self.update_user_availability(request)
        TimeOff::Services::UpdateAvailability.call(time_off_id: request.id, type: "start", version: request.start_date.to_i)
      end

      def self.remove_redis_key(request)
        TimeOff::Services::RemoveFromRedis.call(time_off: request, account_id: request.account_id)
      end

      def self.update_redis_key(request)
        TimeOff::Services::UpdateRedis.call(time_off: request, account_id: request.account_id)
      end

      def self.log_exception(error, action, request)
        AgentAvailability::Logger.error(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: "Error in RequestCallbacksService.#{action} action for time off request: #{request.id}, account: #{request.account_id}",
          exception: error
        )
      end
    end
  end
end
