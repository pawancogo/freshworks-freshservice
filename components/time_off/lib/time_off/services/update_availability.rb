# frozen_string_literal: true
module TimeOff
  module Services
    class UpdateAvailability < ::ApplicationService
      attr_reader :time_off, :user, :calendar, :version, :type

      def initialize(time_off_id:, type:, version:)
        @time_off, @user, @calendar = load_data(time_off_id)
        @type = type
        @version = version
      end

      def call
        return if !time_off || !user || !user.agent || time_off.send("#{type}_date").to_i != version # if time_off is not found or version is not equal to current time_off date (i.e. time_off is updated)
        set_agent_availability
        remove_redis_keys if type == "end"
      end

      def set_agent_availability
        agent = user.agent
        agent.available = (type == "start") ? false : end_time_off?(agent)
        agent.active_since = Time.zone.now
        agent.save!
      end

      private

      def end_time_off?(agent)
        agent.schedule_based_availability_update? ? user_in_active_work_schedule? : true
      end

      def user_in_active_work_schedule?
        BusinessHour::WorkingHoursValidator.new(business_calendar_id: calendar.id).valid?
      end

      def load_data(id)
        time_off = Account.current.time_off_requests.find_by(id: id)
        return [nil, nil, nil] unless time_off
        [time_off, time_off.user, time_off.user&.business_calendar]
      end

      def remove_redis_keys
        TimeOff::Services::RemoveFromRedis.call(time_off: time_off, account_id: time_off.account_id)
      end
    end
  end
end
